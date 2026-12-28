import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

type Role = 'siswa' | 'guru';
type Operation = 'create' | 'update' | 'status' | 'reset_password' | 'deactivate' | 'secure_logins';
type AdminClient = SupabaseClient;

function defaultApiKey(environmentValue: string | undefined) {
  if (!environmentValue) return undefined;
  try {
    const keys = JSON.parse(environmentValue) as Record<string, string>;
    return keys.default;
  } catch {
    return undefined;
  }
}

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

// Email internal acak: tidak boleh dapat dihitung dari nomor identitas.
function privateLoginEmail() {
  return `u${crypto.randomUUID()}@akun.madani.invalid`;
}

async function legacyLoginEmail(identityNumber: string) {
  const bytes = new TextEncoder().encode(identityNumber.trim().toLowerCase());
  const hash = await crypto.subtle.digest('SHA-256', bytes);
  const token = Array.from(new Uint8Array(hash), (value) => value.toString(16).padStart(2, '0')).join('');
  return `u${token}@akun.madani.invalid`;
}

async function resolveClassroom(admin: AdminClient, label: string) {
  const match = label.trim().match(/^(?:wali\s+)?(?:kelas\s*)?([1-6])\s*([a-z0-9]{1,8})$/i);
  if (!match) return null;
  const { data: year, error: yearError } = await admin.from('academic_years')
    .select('id').eq('is_current', true).maybeSingle();
  if (yearError || !year) throw new Error('Tahun ajaran aktif atau rombel belum disiapkan.');
  const { data: classroom, error } = await admin.from('classrooms')
    .select('id,homeroom_teacher_id,school_year_id')
    .eq('school_year_id', year.id)
    .eq('grade', Number(match[1]))
    .ilike('section', match[2])
    .maybeSingle();
  if (error || !classroom) throw new Error(`Rombel ${match[1]}${match[2].toUpperCase()} belum ada di tahun ajaran aktif.`);
  return classroom;
}

async function attachPlacement(
  admin: AdminClient,
  profileId: string,
  role: Role,
  label: string,
) {
  const classroom = await resolveClassroom(admin, label);
  if (role === 'siswa') {
    if (!classroom) throw new Error('Akun siswa harus ditempatkan pada rombel, misalnya Kelas 4A.');
    await moveStudent(admin, profileId, classroom.id);
  } else if (role === 'guru' && classroom) {
    if (/wali kelas/i.test(label)) {
      const { error } = await admin.rpc('admin_set_homeroom_teacher', {
        p_teacher_id: profileId,
        p_classroom_id: classroom.id,
      });
      if (error) throw new Error(error.message);
    }
  }
}

async function moveStudent(admin: AdminClient, studentId: string, classroomId: string) {
  const { error } = await admin.rpc('admin_move_student_enrollment', {
    p_student_id: studentId,
    p_classroom_id: classroomId,
  });
  if (error) throw new Error(error.message);
}

async function secureLogins(admin: AdminClient) {
  const { data: profiles, error } = await admin.from('profiles')
    .select('id,identity_number').in('role', ['siswa', 'guru']);
  if (error) throw new Error(error.message);
  const identities = new Map(profiles.map((item) => [item.id as string, item.identity_number as string]));
  let secured = 0;
  let remaining = 0;
  for (let page = 1; ; page++) {
    const { data, error: listError } = await admin.auth.admin.listUsers({ page, perPage: 200 });
    if (listError) throw new Error(listError.message);
    for (const user of data.users) {
      const identity = identities.get(user.id);
      if (!identity || user.email !== await legacyLoginEmail(identity)) continue;
      // Batasi per panggilan agar tidak melewati batas waktu Edge Function.
      if (secured >= 50) {
        remaining++;
        continue;
      }
      const { error: updateError } = await admin.auth.admin.updateUserById(user.id, {
        email: privateLoginEmail(),
        email_confirm: true,
      });
      if (updateError) throw new Error(updateError.message);
      secured++;
    }
    if (data.users.length < 200) break;
  }
  return { secured, remaining };
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') return new Response('ok', { headers: corsHeaders });
  if (request.method !== 'POST') return response({ error: 'Metode tidak didukung.' }, 405);

  const url = Deno.env.get('SUPABASE_URL');
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY') ??
    Deno.env.get('SUPABASE_PUBLISHABLE_KEY') ??
    defaultApiKey(Deno.env.get('SUPABASE_PUBLISHABLE_KEYS'));
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ??
    Deno.env.get('SUPABASE_SECRET_KEY') ??
    defaultApiKey(Deno.env.get('SUPABASE_SECRET_KEYS'));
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
  if (!callerProfile || callerProfile.role !== 'admin' || callerProfile.status !== 'aktif') {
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

    if (operation === 'secure_logins') {
      result = await secureLogins(admin);
      auditDetails = result;
      affectedId = authData.user.id;
    } else if (operation === 'create') {
      const fullName = String(body.full_name ?? '').trim();
      const identityNumber = String(body.identity_number ?? '').trim();
      const role = String(body.role ?? '') as Role;
      const assignmentLabel = String(body.assignment_label ?? '').trim();
      if (!fullName || fullName.length > 120 || !identityNumber || identityNumber.length > 40 ||
        assignmentLabel.length > 100 || !['siswa', 'guru'].includes(role)) {
        return response({ error: 'Periksa nama, nomor identitas, penempatan, dan peran. Batas nama 120 karakter, identitas 40, dan penempatan 100.' }, 400);
      }
      const { data: duplicate, error: duplicateError } = await admin.from('profiles')
        .select('id').eq('identity_number', identityNumber).maybeSingle();
      if (duplicateError) return response({ error: duplicateError.message }, 400);
      if (duplicate) return response({ error: 'Nomor identitas sudah digunakan akun lain.' }, 400);
      const password = passwordFor(role);
      const email = privateLoginEmail();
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
      if (profileError || !profile) {
        await admin.auth.admin.deleteUser(created.user.id);
        return response({ error: profileError?.message ?? 'Profil pengguna tidak dapat dibuat.' }, 400);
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
        const requestedLabel = String(body.assignment_label ?? '').trim();
        if (!fullName || fullName.length > 120 || !identityNumber || identityNumber.length > 40 ||
          requestedLabel.length > 100 || !['siswa', 'guru'].includes(role)) {
          return response({ error: 'Periksa data pengguna. Batas nama 120 karakter, identitas 40, dan penempatan 100.' }, 400);
        }
        const { data: oldProfile, error: oldError } = await admin.from('profiles')
          .select('full_name,email,identity_number,role,assignment_label').eq('id', id).single();
        if (oldError || !oldProfile) {
          return response({ error: oldError?.message ?? 'Pengguna tidak ditemukan.' }, 404);
        }
        if (oldProfile.role !== role) {
          return response({ error: 'Peran akun tidak dapat diubah setelah dibuat. Buat akun baru agar penempatan kelas tetap konsisten.' }, 400);
        }
        const nextLabel = requestedLabel;
        if ((oldProfile.assignment_label ?? '') !== nextLabel) {
          if (role === 'guru' && nextLabel) {
            const classroom = await resolveClassroom(admin, nextLabel);
            if (classroom && /wali kelas/i.test(nextLabel) &&
              classroom.homeroom_teacher_id && classroom.homeroom_teacher_id !== id) {
              return response({ error: 'Rombel tersebut sudah memiliki wali kelas.' }, 400);
            }
          }
        }
        if (oldProfile.identity_number !== identityNumber) {
          const { data: duplicate, error: duplicateError } = await admin.from('profiles')
            .select('id').eq('identity_number', identityNumber).neq('id', id).maybeSingle();
          if (duplicateError) return response({ error: duplicateError.message }, 400);
          if (duplicate) return response({ error: 'Nomor identitas sudah digunakan akun lain.' }, 400);
        }
        let studentClassroomId: string | null = null;
        if (role === 'siswa') {
          try {
            const classroom = await resolveClassroom(admin, nextLabel);
            if (!classroom) {
              return response({ error: 'Akun siswa harus ditempatkan pada rombel, misalnya Kelas 4A.' }, 400);
            }
            studentClassroomId = classroom.id;
          } catch (error) {
            return response({ error: error instanceof Error ? error.message : 'Pemindahan rombel tidak berhasil.' }, 400);
          }
        }
        const { error: authUpdateError } = await admin.auth.admin.updateUserById(id, {
          user_metadata: { full_name: fullName },
        });
        if (authUpdateError) return response({ error: authUpdateError.message }, 400);
        const { data: profile, error } = await admin.from('profiles').update({
          full_name: fullName,
          identity_number: identityNumber,
          role,
          assignment_label: String(body.assignment_label ?? '').trim() || null,
          email: body.email === undefined
            ? oldProfile.email
            : String(body.email).trim() || null,
          updated_at: new Date().toISOString(),
        }).eq('id', id).select('id,full_name,identity_number,role,status,assignment_label,email').single();
        if (error || !profile) {
          await admin.auth.admin.updateUserById(id, {
            user_metadata: { full_name: oldProfile.full_name },
          });
          return response({ error: error?.message ?? 'Perubahan profil tidak tersimpan.' }, 400);
        }
        if (studentClassroomId) {
          try {
            await moveStudent(admin, id, studentClassroomId);
          } catch (error) {
            return response({ error: error instanceof Error ? error.message : 'Pemindahan rombel tidak berhasil.' }, 400);
          }
        }
        if ((oldProfile.assignment_label ?? '') !== nextLabel) {
          try {
            if (role === 'guru') {
              const classroom = /wali kelas/i.test(nextLabel)
                ? await resolveClassroom(admin, nextLabel)
                : null;
              const { error: placementError } = await admin.rpc(
                'admin_set_homeroom_teacher',
                { p_teacher_id: id, p_classroom_id: classroom?.id ?? null },
              );
              if (placementError) throw new Error(placementError.message);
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
        const { data: target, error: targetError } = await admin.from('profiles')
          .select('role,status').eq('id', id).maybeSingle();
        if (targetError || !target) {
          return response({ error: targetError?.message ?? 'Pengguna tidak ditemukan.' }, 404);
        }
        if (target?.role === 'admin') return response({ error: 'Akun administrator dikelola melalui proses pemulihan khusus.' }, 400);
        const status = operation === 'deactivate' ? 'nonaktif' : String(body.status ?? '');
        if (!['aktif', 'nonaktif', 'terkunci'].includes(status)) {
          return response({ error: 'Status akun tidak valid.' }, 400);
        }
        const { error: authStatusError } = await admin.auth.admin.updateUserById(id, {
          ban_duration: status === 'aktif' ? 'none' : '876000h',
        });
        if (authStatusError) return response({ error: authStatusError.message }, 400);
        const { data: profile, error } = await admin.from('profiles').update({
          status,
          updated_at: new Date().toISOString(),
        }).eq('id', id).select('id,full_name,identity_number,role,status,assignment_label,email').single();
        if (error || !profile) {
          const { error: rollbackError } = await admin.auth.admin.updateUserById(id, {
            ban_duration: target.status === 'aktif' ? 'none' : '876000h',
          });
          return response({
            error: rollbackError
              ? `Status profil gagal diperbarui dan status Auth perlu diperiksa: ${rollbackError.message}`
              : error?.message ?? 'Status pengguna tidak dapat diperbarui.',
          }, rollbackError ? 500 : 400);
        }
        affectedId = id;
        auditDetails = { status };
        result = { profile };
      } else if (operation === 'reset_password') {
        const { data: profile, error: profileError } = await admin.from('profiles')
          .select('role').eq('id', id).single();
        if (profileError || !profile) {
          return response({ error: profileError?.message ?? 'Pengguna tidak ditemukan.' }, 404);
        }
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
