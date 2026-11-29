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

function loginAlias(identityNumber: string) {
  return `${identityNumber.replace(/[^a-zA-Z0-9]/g, '')}@akun.madani.invalid`.toLowerCase();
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
      const email = loginAlias(identityNumber);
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
          .select('identity_number').eq('id', id).single();
        if (oldError) return response({ error: oldError.message }, 404);
        if (oldProfile.identity_number !== identityNumber) {
          const { error: authUpdateError } = await admin.auth.admin.updateUserById(id, {
            email: loginAlias(identityNumber),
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
        affectedId = id;
        auditDetails = { role, identity_number: identityNumber };
        result = { profile };
      } else if (operation === 'status' || operation === 'deactivate') {
        if (id === authData.user.id) return response({ error: 'Admin tidak dapat menonaktifkan akunnya sendiri.' }, 400);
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
