import { createClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

type Role = 'siswa' | 'guru' | 'staf';
type Operation = 'create' | 'update' | 'status' | 'reset_password' | 'deactivate';

function response(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

function passwordFor(role: Role) {
  if (role === 'siswa') {
    const bytes = crypto.getRandomValues(new Uint32Array(1));
    return String(bytes[0] % 1_000_000).padStart(6, '0');
  }
  const bytes = crypto.getRandomValues(new Uint8Array(18));
  return Array.from(bytes, (value) => (value % 36).toString(36)).join('') + 'A!';
}

async function loginAlias(identityNumber: string) {
  const bytes = new TextEncoder().encode(identityNumber.trim().toLowerCase());
  const hash = await crypto.subtle.digest('SHA-256', bytes);
  const token = Array.from(new Uint8Array(hash), (value) => value.toString(16).padStart(2, '0')).join('');
  return `u${token}@akun.madani.invalid`;
}

async function resolveClassroom(admin: ReturnType<typeof createClient>, label: string) {
  const match = label.match(/(?:kelas\s*)?([1-6])\s*([a-z])\b/i);
  if (!match) return null;
  const { data: year, error: yearError } = await admin.from('academic_years')
    .select('id').eq('is_current', true).maybeSingle();
  if (yearError || !year) throw new Error('Tahun ajaran aktif atau rombel belum disiapkan.');
  const { data: classroom, error } = await admin.from('classrooms')
    .select('id,homeroom_teacher_id')
    .eq('school_year_id', year.id)
    .eq('grade', Number(match[1]))
    .ilike('section', match[2])
    .maybeSingle();
  if (error || !classroom) throw new Error(`Rombel ${match[1]}${match[2].toUpperCase()} belum ada di tahun ajaran aktif.`);
  return classroom;
}

async function attachPlacement(
  admin: ReturnType<typeof createClient>,
  profileId: string,
  role: Role,
  label: string,
) {
  const classroom = await resolveClassroom(admin, label);
  if (role === 'siswa') {
    if (!classroom) throw new Error('Akun siswa harus ditempatkan pada rombel, misalnya Kelas 4A.');
    const { error } = await admin.from('student_enrollments').insert({
      student_id: profileId,
      classroom_id: classroom.id,
    });
    if (error) throw new Error(error.message);
  } else if (role === 'guru' && classroom) {
    if (/wali kelas/i.test(label)) {
      if (classroom.homeroom_teacher_id && classroom.homeroom_teacher_id !== profileId) {
        throw new Error('Rombel tersebut sudah memiliki wali kelas.');
      }
      const { error } = await admin.from('classrooms')
        .update({ homeroom_teacher_id: profileId }).eq('id', classroom.id);
      if (error) throw new Error(error.message);
    } else {
      const { data: term, error: termError } = await admin.from('terms')
        .select('id,academic_years!inner(is_current)')
        .eq('academic_years.is_current', true)
        .eq('period', 'genap')
        .maybeSingle();
      if (termError || !term) throw new Error('Semester genap tahun ajaran aktif belum disiapkan.');
      const { error } = await admin.from('teacher_assignments').insert({
        teacher_id: profileId,
        classroom_id: classroom.id,
        term_id: term.id,
        subject_name: label,
      });
      if (error) throw new Error(error.message);
    }
  }
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return response({ error: 'Metode tidak didukung.' }, 405);

  const url = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ?? Deno.env.get('SUPABASE_PUBLISHABLE_KEY');
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? Deno.env.get('SUPABASE_SECRET_KEY');
  const authorization = request.headers.get('Authorization');
  if (!url || !anonKey || !serviceKey || !authorization) {
    return response({ error: 'Layanan belum dikonfigurasi.' }, 500);
  }

  const callerClient = createClient(url, anonKey, {
    global: { headers: { Authorization: authorization } },
    auth: { persistSession: false, autoRefreshToken: false },
  });
  const { data: authData, error: authError } = await callerClient.auth.getUser();
  if (authError || !authData.user) return response({ error: 'Sesi login tidak valid.' }, 401);
  const { data: callerProfile } = await callerClient.from('profiles')
    .select('role,status').eq('id', authData.user.id).maybeSingle();
  if (callerProfile?.role !== 'admin' || callerProfile.status !== 'aktif') {
    return response({ error: 'Akses khusus admin.' }, 403);
  }

  const admin = createClient(url, serviceKey, {
    auth: { persistSession: false, autoRefreshToken: false },
  });

  try {
    const body = await request.json();
    const operation = body.operation as Operation;
    let affectedId = '';
    let auditDetails: Record<string, unknown> = {};
    let result: Record<string, unknown> = {};

    if (operation === 'create') {
      const fullName = String(body.full_name ?? '').trim();
      const identityNumber = String(body.identity_number ?? '').trim();
      const role = String(body.role ?? '') as Role;
      const assignmentLabel = String(body.assignment_label ?? '').trim();
      if (!fullName || !identityNumber || !['siswa', 'guru', 'staf'].includes(role)) {
        return response({ error: 'Nama, nomor identitas, dan peran wajib diisi.' }, 400);
      }
      const password = passwordFor(role);
      const email = await loginAlias(identityNumber);
      const { data: created, error: createError } = await admin.auth.admin.createUser({
        email,
        password,
        email_confirm: true,
        user_metadata: { full_name: fullName },
      });
      if (createError || !created.user) {
        return response({ error: createError?.message ?? 'Akun autentikasi tidak dapat dibuat.' }, 400);
      }
      const { data: profile, error: profileError } = await admin.from('profiles').insert({
        id: created.user.id,
        full_name: fullName,
        identity_number: identityNumber,
        role,
        status: 'aktif',
        assignment_label: assignmentLabel || null,
        email: body.email ? String(body.email).trim() : null,
      }).select('id,full_name,identity_number,role,status,assignment_label,email').single();
      if (profileError) {
        await admin.auth.admin.deleteUser(created.user.id);
        return response({ error: profileError.message }, 400);
      }
      try {
        await attachPlacement(admin, profile.id, role, assignmentLabel);
      } catch (error) {
        await admin.from('profiles').delete().eq('id', profile.id);
        await admin.auth.admin.deleteUser(created.user.id);
        return response({ error: error instanceof Error ? error.message : 'Penempatan akun tidak berhasil.' }, 400);
      }
      affectedId = profile.id;
      auditDetails = { role, identity_number: identityNumber };
      result = { profile, temporary_password: password };
    } else {
      const id = String(body.id ?? '');
      if (!id) return response({ error: 'ID pengguna wajib diisi.' }, 400);
      if (operation === 'update') {
        const fullName = String(body.full_name ?? '').trim();
        const identityNumber = String(body.identity_number ?? '').trim();
        const role = String(body.role ?? '') as Role;
        if (!fullName || !identityNumber || !['siswa', 'guru', 'staf'].includes(role)) {
          return response({ error: 'Data pengguna tidak lengkap atau peran tidak valid.' }, 400);
        }
        const { data: oldProfile, error: oldError } = await admin.from('profiles')
          .select('identity_number,role,assignment_label').eq('id', id).single();
        if (oldError) return response({ error: oldError.message }, 404);
        if (oldProfile.role !== role) {
          return response({ error: 'Peran akun tidak dapat diubah setelah dibuat. Buat akun baru agar penempatan kelas tetap konsisten.' }, 400);
        }
        if (oldProfile.identity_number !== identityNumber) {
          const { error: authUpdateError } = await admin.auth.admin.updateUserById(id, {
            email: await loginAlias(identityNumber),
            email_confirm: true,
          });
          if (authUpdateError) return response({ error: authUpdateError.message }, 400);
        }
        const { data: profile, error } = await admin.from('profiles').update({
          full_name: fullName,
          identity_number: identityNumber,
          role,
          assignment_label: String(body.assignment_label ?? '').trim() || null,
          email: body.email ? String(body.email).trim() : null,
          updated_at: new Date().toISOString(),
        }).eq('id', id).select('id,full_name,identity_number,role,status,assignment_label,email').single();
        if (error) return response({ error: error.message }, 400);
        const nextLabel = String(body.assignment_label ?? '').trim();
        if (oldProfile.assignment_label !== nextLabel) {
          try {
            if (role === 'siswa') {
              const classroom = await resolveClassroom(admin, nextLabel);
              if (!classroom) throw new Error('Akun siswa harus ditempatkan pada rombel, misalnya Kelas 4A.');
              const { data: currentEnrollment } = await admin.from('student_enrollments')
                .select('id,classroom_id').eq('student_id', id).is('ended_at', null).maybeSingle();
              if (currentEnrollment?.classroom_id !== classroom.id) {
                if (currentEnrollment) {
                  await admin.from('student_enrollments').update({ ended_at: new Date().toISOString().slice(0, 10) })
                    .eq('id', currentEnrollment.id);
                }
                const { error: enrollmentError } = await admin.from('student_enrollments').insert({
                  student_id: id,
                  classroom_id: classroom.id,
                });
                if (enrollmentError) throw new Error(enrollmentError.message);
              }
            } else if (role === 'guru') {
              await admin.from('teacher_assignments').delete().eq('teacher_id', id);
              await admin.from('classrooms').update({ homeroom_teacher_id: null })
                .eq('homeroom_teacher_id', id);
              await attachPlacement(admin, id, role, nextLabel);
            }
          } catch (error) {
            return response({ error: error instanceof Error ? error.message : 'Penempatan akun tidak berhasil.' }, 400);
          }
        }
        affectedId = id;
        auditDetails = { role, identity_number: identityNumber };
        result = { profile };
      } else if (operation === 'status' || operation === 'deactivate') {
        if (id === authData.user.id) return response({ error: 'Admin tidak dapat menonaktifkan akunnya sendiri.' }, 400);
        const { data: target } = await admin.from('profiles').select('role').eq('id', id).maybeSingle();
        if (target?.role === 'admin') return response({ error: 'Akun administrator dikelola melalui proses pemulihan khusus.' }, 400);
        const status = operation === 'deactivate' ? 'nonaktif' : String(body.status ?? '');
        if (!['aktif', 'nonaktif', 'terkunci'].includes(status)) {
          return response({ error: 'Status akun tidak valid.' }, 400);
        }
        const { data: profile, error } = await admin.from('profiles').update({
          status,
          updated_at: new Date().toISOString(),
        }).eq('id', id).select('id,full_name,identity_number,role,status,assignment_label,email').single();
        if (error) return response({ error: error.message }, 400);
        affectedId = id;
        auditDetails = { status };
        result = { profile };
      } else if (operation === 'reset_password') {
        const { data: profile, error: profileError } = await admin.from('profiles')
          .select('role').eq('id', id).single();
        if (profileError) return response({ error: profileError.message }, 404);
        if (profile.role === 'admin') return response({ error: 'Reset sandi administrator dilakukan lewat Supabase Auth.' }, 400);
        const temporaryPassword = passwordFor(profile.role as Role);
        const { error } = await admin.auth.admin.updateUserById(id, { password: temporaryPassword });
        if (error) return response({ error: error.message }, 400);
        affectedId = id;
        auditDetails = { operation: 'reset_password' };
        result = { temporary_password: temporaryPassword };
      } else {
        return response({ error: 'Operasi tidak dikenal.' }, 400);
      }
    }

    await admin.from('audit_logs').insert({
      actor_id: authData.user.id,
      action: operation,
      entity_type: 'profile',
      entity_id: affectedId,
      details: auditDetails,
    });
    return response(result);
  } catch (error) {
    console.error('admin-users failed', error);
    return response({ error: 'Permintaan tidak dapat diproses.' }, 500);
  }
});
