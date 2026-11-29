import { createClient } from '@supabase/supabase-js';

const config = window.ADMIN_BACKEND_CONFIG;
if (!config?.url || !config?.publishableKey) {
  document.getElementById('storageLabel').textContent = 'Mode pratinjau browser';
} else {
  const supabase = createClient(config.url, config.publishableKey, {
    auth: { persistSession: true, autoRefreshToken: true },
  });
  const main = document.querySelector('.main');
  const gate = document.createElement('div');
  gate.style.cssText = 'position:fixed;inset:0;z-index:20;background:#f9f9ff;display:grid;place-items:center;padding:20px';
  gate.innerHTML = `<form id="adminLogin" style="width:min(400px,100%);background:white;padding:28px;border-radius:14px;box-shadow:0 8px 30px #0001"><img src="../icons/Icon-192.png" alt="" width="44" height="44"><h1 style="font-size:22px;margin:14px 0 5px">Masuk Admin</h1><p style="font-size:12px;color:#526052;margin:0 0 18px">Gunakan akun administrator portal sekolah.</p><label style="display:block;font-size:11px;font-weight:700;margin:12px 0 5px" for="adminEmail">Email admin</label><input id="adminEmail" type="email" required autocomplete="username" style="width:100%;height:42px;padding:0 11px;border:1px solid #e2e8f0;border-radius:8px"><label style="display:block;font-size:11px;font-weight:700;margin:12px 0 5px" for="adminPassword">Kata sandi</label><input id="adminPassword" type="password" required autocomplete="current-password" style="width:100%;height:42px;padding:0 11px;border:1px solid #e2e8f0;border-radius:8px"><button id="loginSubmit" class="btn primary" style="margin-top:18px;width:100%;justify-content:center">Masuk</button><div id="loginError" role="alert" style="font-size:11px;color:#b42318;margin-top:12px"></div></form>`;
  document.body.append(gate);
  main.style.visibility = 'hidden';
  document.getElementById('storageLabel').textContent = 'Terhubung ke database';
  document.querySelector('.notice .tag').textContent = 'Database terhubung';
  document.querySelector('.table-foot span:last-child').textContent = 'Aksi akun dicatat di log audit.';

  const prettyRole = (role) => ({ siswa: 'Siswa', guru: 'Guru', staf: 'Staf' })[role] ?? role;
  const dbRole = (role) => ({ Siswa: 'siswa', Guru: 'guru', Staf: 'staf' })[role] ?? role.toLowerCase();
  const prettyStatus = (status) => ({ aktif: 'Aktif', nonaktif: 'Nonaktif', terkunci: 'Nonaktif' })[status] ?? 'Nonaktif';
  const backendError = (error) => error?.message || 'Permintaan ke server gagal.';

  async function fetchProfiles() {
    const { data, error } = await supabase.from('profiles')
      .select('id,full_name,identity_number,role,status,assignment_label,email')
      .neq('role', 'admin')
      .order('full_name');
    if (error) throw error;
    window.users = data.map((profile) => ({
      id: profile.id,
      name: profile.full_name,
      identity: profile.identity_number,
      role: prettyRole(profile.role),
      placement: profile.assignment_label || '',
      status: prettyStatus(profile.status),
      email: profile.email || '',
    }));
    window.render();
  }

  async function callAdmin(operation, fields = {}) {
    const { data, error } = await supabase.functions.invoke('admin-users', {
      body: { operation, ...fields },
    });
    if (error) throw error;
    if (data?.error) throw new Error(data.error);
    return data;
  }

  async function enterAdmin(session) {
    if (!session) return false;
    const { data: profile, error } = await supabase.from('profiles')
      .select('role,status,full_name').eq('id', session.user.id).maybeSingle();
    if (error || profile?.role !== 'admin' || profile.status !== 'aktif') {
      await supabase.auth.signOut();
      document.getElementById('loginError').textContent = 'Akun ini tidak memiliki akses admin.';
      return false;
    }
    await fetchProfiles();
    document.querySelector('.profile-copy b').textContent = profile.full_name || 'Admin Portal';
    gate.remove();
    main.style.visibility = 'visible';
    return true;
  }

  document.getElementById('adminLogin').addEventListener('submit', async (event) => {
    event.preventDefault();
    const button = document.getElementById('loginSubmit');
    const errorBox = document.getElementById('loginError');
    button.disabled = true;
    errorBox.textContent = '';
    try {
      const { data, error } = await supabase.auth.signInWithPassword({
        email: document.getElementById('adminEmail').value.trim(),
        password: document.getElementById('adminPassword').value,
      });
      if (error) throw error;
      await enterAdmin(data.session);
    } catch (error) {
      errorBox.textContent = backendError(error);
    } finally {
      button.disabled = false;
    }
  });

  supabase.auth.getSession().then(({ data }) => enterAdmin(data.session));
  supabase.auth.onAuthStateChange((event, session) => {
    if (event === 'SIGNED_OUT' && !gate.isConnected) location.reload();
    if (event === 'TOKEN_REFRESHED' && !session) location.reload();
  });

  // The original page remains a no-backend demo when no config file is present.
  // When configured, intercept local-only mutations and persist through Edge Functions.
  document.getElementById('userForm').addEventListener('submit', async (event) => {
    event.preventDefault();
    event.stopImmediatePropagation();
    const id = document.getElementById('userId').value;
    const fields = {
      id,
      full_name: document.getElementById('name').value.trim(),
      identity_number: document.getElementById('identity').value.trim(),
      role: dbRole(document.getElementById('role').value),
      assignment_label: document.getElementById('placement').value.trim(),
    };
    try {
      const result = await callAdmin(id ? 'update' : 'create', fields);
      await fetchProfiles();
      document.getElementById('userDialog').close();
      if (result.temporary_password) {
        window.alert(`Kredensial sementara untuk ${fields.identity_number}: ${result.temporary_password}\n\nSampaikan langsung kepada pengguna dan jangan simpan di spreadsheet.`);
      }
      window.toast(id ? 'Perubahan pengguna disimpan.' : 'Pengguna dibuat.');
    } catch (error) {
      window.toast(backendError(error));
    }
  }, true);

  document.getElementById('userRows').addEventListener('click', async (event) => {
    const button = event.target.closest('[data-action]');
    if (!button) return;
    event.preventDefault();
    event.stopImmediatePropagation();
    const user = window.users.find((item) => item.id === button.dataset.id);
    if (!user) return;
    try {
      if (button.dataset.action === 'edit') {
        window.openForm(user);
      } else if (button.dataset.action === 'toggle') {
        await callAdmin('status', {
          id: user.id,
          status: user.status === 'Aktif' ? 'nonaktif' : 'aktif',
        });
        await fetchProfiles();
        window.toast('Status akun diperbarui.');
      } else if (button.dataset.action === 'delete') {
        const confirmed = window.confirm(`Nonaktifkan akun ${user.name}? Data dan riwayat belajar tetap disimpan.`);
        if (!confirmed) return;
        await callAdmin('deactivate', { id: user.id });
        await fetchProfiles();
        window.toast('Akun dinonaktifkan.');
      } else if (button.dataset.action === 'reset_password') {
        const confirmed = window.confirm(`Buat kredensial sementara baru untuk ${user.name}?`);
        if (!confirmed) return;
        const result = await callAdmin('reset_password', { id: user.id });
        window.alert(`PIN/kata sandi sementara untuk ${user.identity}: ${result.temporary_password}\n\nSampaikan langsung kepada pengguna.`);
      }
    } catch (error) {
      window.toast(backendError(error));
    }
  }, true);

  document.getElementById('importBtn').addEventListener('click', (event) => {
    event.preventDefault();
    event.stopImmediatePropagation();
    window.toast('Impor massal ke database perlu file template dan proses validasi khusus.');
  }, true);
  document.getElementById('importFile').addEventListener('change', (event) => { event.target.value = ''; }, true);

  const logoutButton = document.createElement('button');
  logoutButton.className = 'btn';
  logoutButton.textContent = 'Keluar';
  logoutButton.addEventListener('click', () => supabase.auth.signOut());
  document.querySelector('.admin-profile').append(logoutButton);
}
