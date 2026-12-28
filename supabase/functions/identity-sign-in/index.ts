import { createClient, type SupabaseClient } from 'npm:@supabase/supabase-js@2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
};

function response(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  });
}

async function identityHash(identityNumber: string) {
  const bytes = new TextEncoder().encode(identityNumber.trim().toLowerCase());
  const digest = await crypto.subtle.digest('SHA-256', bytes);
  return Array.from(new Uint8Array(digest), (value) => value.toString(16).padStart(2, '0')).join('');
}

function defaultApiKey(environmentValue: string | undefined) {
  if (!environmentValue) return undefined;
  try {
    const keys = JSON.parse(environmentValue) as Record<string, string>;
    return keys.default;
  } catch {
    return undefined;
  }
}

async function currentLoginEmail(admin: SupabaseClient, userId: string) {
  const { data, error } = await admin.auth.admin.getUserById(userId);
  if (error || !data.user?.email) throw error ?? new Error('Email internal akun tidak ditemukan.');
  return data.user.email;
}

// Email lama dapat dihitung dari nomor identitas, sehingga batas percobaan bisa
// dilewati lewat endpoint Auth. Ganti dengan nilai acak saat akun pertama dipakai.
async function privateLoginEmail(admin: SupabaseClient, userId: string, hashedIdentity: string) {
  const email = await currentLoginEmail(admin, userId);
  if (email !== `u${hashedIdentity}@akun.madani.invalid`) return email;
  const privateEmail = `u${crypto.randomUUID()}@akun.madani.invalid`;
  const { error } = await admin.auth.admin.updateUserById(userId, {
    email: privateEmail,
    email_confirm: true,
  });
  if (error) throw error;
  return privateEmail;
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
  if (!url || !anonKey || !serviceKey) return response({ error: 'Layanan belum dikonfigurasi.' }, 500);

  try {
    const body = await request.json();
    const identityNumber = String(body.identity_number ?? '').trim();
    const password = String(body.password ?? '');
    if (!identityNumber || !password || identityNumber.length > 40 || password.length > 100) {
      return response({ error: 'Nomor identitas atau PIN/kata sandi tidak valid.' }, 400);
    }

    const admin = createClient(url, serviceKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const hashedIdentity = await identityHash(identityNumber);
    const { data: attempt } = await admin.from('login_attempt_limits')
      .select('locked_until').eq('identity_hash', hashedIdentity).maybeSingle();
    if (attempt?.locked_until && new Date(attempt.locked_until).getTime() > Date.now()) {
      return response({ error: 'Terlalu banyak percobaan. Coba lagi dalam 15 menit.' }, 429);
    }

    const { data: profile } = await admin.from('profiles')
      .select('id,full_name,identity_number,role,status,assignment_label')
      .eq('identity_number', identityNumber).maybeSingle();
    if (!profile || profile.status !== 'aktif' || profile.role === 'admin') {
      await admin.rpc('register_login_failure', { p_identity_hash: hashedIdentity });
      return response({ error: 'Nomor identitas atau PIN/kata sandi tidak valid.' }, 401);
    }

    const publicClient = createClient(url, anonKey, {
      auth: { persistSession: false, autoRefreshToken: false },
    });
    const email = await privateLoginEmail(admin, profile.id, hashedIdentity);
    let { data: signedIn, error } = await publicClient.auth.signInWithPassword({ email, password });
    if (error) {
      // Login bersamaan dapat mengganti email internal di antara dua langkah di atas.
      const latest = await currentLoginEmail(admin, profile.id);
      if (latest !== email) {
        ({ data: signedIn, error } = await publicClient.auth.signInWithPassword({
          email: latest,
          password,
        }));
      }
    }
    if (error || !signedIn.session) {
      await admin.rpc('register_login_failure', { p_identity_hash: hashedIdentity });
      return response({ error: 'Nomor identitas atau PIN/kata sandi tidak valid.' }, 401);
    }
    await admin.rpc('clear_login_failures', { p_identity_hash: hashedIdentity });
    return response({
      access_token: signedIn.session.access_token,
      refresh_token: signedIn.session.refresh_token,
      expires_in: signedIn.session.expires_in,
      token_type: signedIn.session.token_type,
      profile,
    });
  } catch (error) {
    console.error('identity-sign-in failed', error);
    return response({ error: 'Permintaan masuk tidak dapat diproses.' }, 500);
  }
});
