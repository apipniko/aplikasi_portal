import { createClient } from '@supabase/supabase-js';
import { readUserImport, toCsv } from './user-import.js';

function showCredentialDialog(identity, password) {
  const dialog = document.createElement('dialog');
  dialog.className = 'academic-dialog';
  dialog.innerHTML = `<div class="academic-form"><div class="academic-form-mark"><span class="icon">key</span></div><h2>Kredensial sementara</h2><p>Sampaikan langsung kepada pengguna. Demi keamanan, kredensial ini hanya ditampilkan saat akun dibuat.</p><div class="credential-values"><div><small>Nomor identitas</small><b class="credential-identity"></b></div><div><small>Kata sandi sementara</small><b class="credential-password"></b></div></div><div class="academic-form-actions"><button type="button" class="btn credential-copy">Salin</button><button type="button" class="btn primary credential-close">Selesai</button></div></div>`;
  dialog.querySelector('.credential-identity').textContent = identity;
  dialog.querySelector('.credential-password').textContent = password;
  document.body.append(dialog);
  const close = () => { dialog.close(); dialog.remove(); };
  dialog.querySelector('.credential-close').onclick = close;
  dialog.querySelector('.credential-copy').onclick = async () => {
    await navigator.clipboard.writeText(`Identitas: ${identity}\nKata sandi: ${password}`);
    dialog.querySelector('.credential-copy').textContent = 'Tersalin';
  };
  dialog.addEventListener('cancel', (event) => { event.preventDefault(); close(); }, { once: true });
  dialog.showModal();
}

const config = window.ADMIN_BACKEND_CONFIG;
if (!config?.url || !config?.publishableKey) {
  document.getElementById('storageLabel').textContent = 'Mode pratinjau browser';
  document.documentElement.classList.add('admin-ready');
  document.getElementById('adminStartup')?.remove();
} else {
  const supabase = createClient(config.url, config.publishableKey, {
    auth: { persistSession: true, autoRefreshToken: true },
  });
  const main = document.querySelector('.main');
  const gate = document.createElement('div');
  gate.style.cssText = 'position:fixed;inset:0;z-index:20;background:#f9f9ff;display:grid;place-items:center;padding:20px';
  gate.innerHTML = `<form id="adminLogin" style="width:min(400px,100%);background:white;padding:28px;border-radius:14px;box-shadow:0 8px 30px #0001"><img src="../icons/Icon-192.png" alt="" width="44" height="44"><h1 style="font-size:22px;margin:14px 0 5px">Masuk Admin</h1><p style="font-size:12px;color:#526052;margin:0 0 18px">Gunakan akun administrator portal sekolah.</p><label style="display:block;font-size:12px;font-weight:700;margin:12px 0 5px" for="adminEmail">Email admin</label><input id="adminEmail" type="email" required autocomplete="username" style="width:100%;height:42px;padding:0 11px;border:1px solid #e2e8f0;border-radius:8px"><label style="display:block;font-size:12px;font-weight:700;margin:12px 0 5px" for="adminPassword">Kata sandi</label><input id="adminPassword" type="password" required autocomplete="current-password" style="width:100%;height:42px;padding:0 11px;border:1px solid #e2e8f0;border-radius:8px"><button id="loginSubmit" class="btn primary" style="margin-top:18px;width:100%;justify-content:center">Masuk</button><div id="loginError" role="alert" style="font-size:12px;color:#b42318;margin-top:12px"></div></form>`;
  gate.querySelector('img').src = '../../assets/images/school_logo.png';
  document.body.append(gate);
  main.style.visibility = 'hidden';
  document.getElementById('storageLabel').textContent = 'Menunggu login admin';
  document.getElementById('statusField').hidden = true;
  document.querySelector('#userForm > p').textContent = 'Status akun diubah melalui tombol Aktifkan/Nonaktifkan pada daftar.';
  document.querySelector('.notice .tag').textContent = 'Database terhubung';
  document.querySelector('.table-foot span:last-child').textContent = 'Aksi akun dicatat di log audit.';

  const prettyRole = (role) => ({ siswa: 'Siswa', guru: 'Guru' })[role] ?? role;
  const dbRole = (role) => ({ Siswa: 'siswa', Guru: 'guru' })[role] ?? role.toLowerCase();
  const prettyStatus = (status) => ({ aktif: 'Aktif', nonaktif: 'Nonaktif', terkunci: 'Nonaktif' })[status] ?? 'Nonaktif';
  const backendError = (error) => error?.message || 'Permintaan ke server gagal.';

  const activeYearClasses = () => {
    const { years = [], classes = [] } = window.academicData ?? {};
    const activeId = years.find((year) => year.is_current)?.id;
    return classes.filter((item) => item.school_year_id === activeId);
  };
  const downloadCsv = (name, rows) => {
    const url = URL.createObjectURL(new Blob(['\uFEFF', toCsv(rows)], { type: 'text/csv;charset=utf-8' }));
    const link = document.createElement('a');
    link.href = url;
    link.download = name;
    link.click();
    setTimeout(() => URL.revokeObjectURL(url), 1000);
  };

  const placementSelect = document.getElementById('placement');
  function populatePlacementOptions(role, selected = '') {
    const classes = activeYearClasses();
    const choices = role === 'Siswa'
      ? classes.map((item) => ({ value: `Kelas ${item.grade}${item.section}`, label: `Kelas ${item.grade}${item.section}` }))
      : role === 'Guru'
      ? [
          { value: 'Guru pengampu', label: 'Guru pengampu — atur mapel di Data Akademik' },
          ...classes.map((item) => ({ value: `Wali Kelas ${item.grade}${item.section}`, label: `Wali Kelas ${item.grade}${item.section}` })),
        ]
      : [{ value: '', label: 'Tanpa penempatan khusus' }];
    if (selected && !choices.some((item) => item.value === selected)) {
      choices.unshift({ value: selected, label: selected });
    }
    placementSelect.replaceChildren(new Option('Pilih penempatan', ''), ...choices.map((item) => new Option(item.label, item.value)));
    placementSelect.value = selected;
  }
  document.getElementById('role').addEventListener('change', (event) => {
    populatePlacementOptions(event.target.value, '');
  });
  const originalOpenForm = window.openForm;
  window.openForm = (user) => {
    originalOpenForm(user);
    populatePlacementOptions(document.getElementById('role').value, user?.placement ?? '');
  };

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
    if (error) {
      // Pesan asli server ada di badan respons, bukan di error.message.
      const body = await error.context?.json?.().catch(() => null);
      throw new Error(body?.error || backendError(error));
    }
    if (data?.error) throw new Error(data.error);
    return data;
  }

  async function enterAdmin(session) {
    if (!session) return false;
    const errorBox = document.getElementById('loginError');
    try {
      const { data: profile, error } = await supabase.from('profiles')
        .select('role,status,full_name').eq('id', session.user.id).maybeSingle();
      if (error) throw error;
      if (profile?.role !== 'admin' || profile.status !== 'aktif') {
        await supabase.auth.signOut();
        errorBox.textContent = 'Akun ini tidak memiliki akses admin.';
        return false;
      }
      await fetchProfiles();
      await renderAcademicTools();
      document.querySelector('.profile-copy b').textContent = profile.full_name || 'Admin Portal';
      gate.remove();
      main.style.visibility = 'visible';
      document.documentElement.classList.add('admin-ready');
      document.getElementById('storageLabel').textContent = 'Terhubung ke data sekolah';
      document.getElementById('adminStartup')?.remove();
      return true;
    } catch (error) {
      errorBox.textContent = `Data admin gagal dimuat: ${backendError(error)}`;
      return false;
    }
  }

  async function renderAcademicTools() {
    const host = document.getElementById('academicAdmin');
    if (!host) return;
    host.innerHTML = `<div id="academicError" role="status" style="color:#b42318;font-size:14px"></div><div class="panel" data-panel="akademik" style="padding:18px"><div class="eyebrow">Pengaturan sekolah</div><h2 style="margin:6px 0">Data Akademik</h2><p style="font-size:12px;color:#526052">Siapkan tahun ajaran, semester, rombel, ruang, dan jadwal untuk portal guru dan siswa.</p><div class="actions"><button class="btn" id="yearAdd">Tambah tahun ajaran</button><button class="btn" id="yearActivate">Aktifkan tahun</button><button class="btn" id="termAdd">Tambah semester</button><button class="btn" id="classAdd">Tambah rombel</button><button class="btn" id="roomAdd">Tambah ruang</button><button class="btn primary" id="scheduleAdd">Tambah jadwal</button></div><div id="academicSummary" style="margin-top:14px;font-size:12px;color:#526052">Memuat data akademik...</div></div>
      <div class="panel" data-panel="penugasan" style="padding:18px"><div class="eyebrow">Akses guru</div><h2 style="margin:6px 0">Penugasan Guru</h2><p style="font-size:12px;color:#526052">Penugasan memberi guru akses ke materi, kiriman, dan nilai mapel di rombel. Cabut penugasan yang sudah tidak berlaku.</p><div id="teacherAssignmentList" style="font-size:12px"></div></div>
      <div class="panel" data-panel="pengumuman" style="padding:18px"><div class="eyebrow">Informasi sekolah</div><h2 style="margin:6px 0">Pengumuman</h2><p style="font-size:12px;color:#526052">Terbitkan pengumuman untuk seluruh sekolah atau satu rombel.</p><div class="actions"><button class="btn primary" id="announcementAdd"><span class="icon">campaign</span>Buat pengumuman</button></div><div id="announcementList" style="margin-top:14px;font-size:12px"></div></div>
      <div class="panel" data-panel="keamanan" style="padding:18px"><div class="eyebrow">Keamanan</div><h2 style="margin:6px 0">Akun login lama</h2><p style="font-size:12px;color:#526052">Jalankan sekali setelah pembaruan server agar batas percobaan login berlaku untuk semua akun. PIN dan kata sandi tidak berubah.</p><div class="actions"><button class="btn" id="secureLogins"><span class="icon">lock</span>Amankan akun lama</button></div></div>`;
    const errorBox = () => document.getElementById('academicError');
    const fail = (error) => { errorBox().textContent = backendError(error); };
    const dayNames = ['','Senin','Selasa','Rabu','Kamis','Jumat','Sabtu'];
    const openForm = ({ title, description = '', fields, submitText = 'Simpan' }) => new Promise((resolve) => {
      const dialog = document.createElement('dialog');
      dialog.className = 'academic-dialog';
      dialog.innerHTML = `<form method="dialog" class="academic-form"><div class="academic-form-mark"><span class="icon">edit_note</span></div><h2>${esc(title)}</h2><p>${esc(description)}</p><div class="academic-fields"></div><div class="academic-form-error" role="alert"></div><div class="academic-form-actions"><button type="button" class="btn academic-cancel">Batal</button><button type="submit" class="btn primary academic-submit">${esc(submitText)}</button></div></form>`;
      const form = dialog.querySelector('form');
      const fieldHost = dialog.querySelector('.academic-fields');
      for (const field of fields) {
        const wrap = document.createElement('label');
        wrap.className = `academic-field${field.full ? ' full' : ''}`;
        const label = document.createElement('span');
        label.textContent = field.label;
        wrap.append(label);
        let control;
        if (field.type === 'textarea') {
          control = document.createElement('textarea');
          control.rows = 5;
          control.style.cssText = 'width:100%;padding:10px;border:1px solid #e2e8f0;border-radius:8px;font:inherit;resize:vertical';
        } else if (field.type === 'select') {
          control = document.createElement('select');
          for (const option of field.options) {
            const item = document.createElement('option');
            item.value = option.value;
            item.textContent = option.label;
            control.append(item);
          }
        } else {
          control = document.createElement('input');
          control.type = field.type || 'text';
          if (field.placeholder) control.placeholder = field.placeholder;
          if (field.min !== undefined) control.min = field.min;
          if (field.max !== undefined) control.max = field.max;
          if (field.step !== undefined) control.step = field.step;
        }
        control.name = field.name;
        control.required = Boolean(field.required);
        control.value = field.value ?? '';
        wrap.append(control);
        if (field.hint) {
          const hint = document.createElement('small');
          hint.textContent = field.hint;
          wrap.append(hint);
        }
        fieldHost.append(wrap);
      }
      document.body.append(dialog);
      const close = (value) => {
        dialog.close();
        dialog.remove();
        resolve(value);
      };
      dialog.querySelector('.academic-cancel').onclick = () => close(null);
      dialog.addEventListener('cancel', (event) => { event.preventDefault(); close(null); }, { once: true });
      form.addEventListener('submit', (event) => {
        event.preventDefault();
        if (!form.reportValidity()) return;
        close(Object.fromEntries(new FormData(form).entries()));
      });
      dialog.showModal();
      dialog.querySelector('input,select')?.focus();
    });
    const openConfirm = (title, description, confirmText = 'Lanjutkan') => new Promise((resolve) => {
      const dialog = document.createElement('dialog');
      dialog.className = 'academic-dialog';
      dialog.innerHTML = `<div class="academic-form"><div class="academic-form-mark"><span class="icon">help</span></div><h2>${esc(title)}</h2><p>${esc(description)}</p><div class="academic-form-actions"><button type="button" class="btn academic-cancel">Batal</button><button type="button" class="btn primary academic-confirm">${esc(confirmText)}</button></div></div>`;
      document.body.append(dialog);
      const close = (value) => { dialog.close(); dialog.remove(); resolve(value); };
      dialog.querySelector('.academic-cancel').onclick = () => close(false);
      dialog.querySelector('.academic-confirm').onclick = () => close(true);
      dialog.addEventListener('cancel', (event) => { event.preventDefault(); close(false); }, { once: true });
      dialog.showModal();
    });
    window.openAdminConfirm = openConfirm;
    async function refresh() {
      const [years, terms, classes, rooms, schedules, teachers, assignments, announcements] = await Promise.all([
        supabase.from('academic_years').select('id,name,is_current').order('name'),
        supabase.from('terms').select('id,period,academic_year_id,starts_on,ends_on,academic_years(name)').order('period'),
        supabase.from('classrooms').select('id,name,grade,section,school_year_id').order('grade'),
        supabase.from('rooms').select('id,name').order('name'),
        supabase.from('schedule_entries').select('id,weekday,subject_name,starts_at,ends_at,term_id,classroom_id,teacher_id,room_id,classrooms(grade,section),rooms(name),profiles!schedule_entries_teacher_id_fkey(full_name)').order('weekday').order('starts_at'),
        supabase.from('profiles').select('id,full_name').eq('role','guru').eq('status','aktif').order('full_name'),
        supabase.from('teacher_assignments').select('id,teacher_id,classroom_id,subject_name,classrooms(grade,section,school_year_id),profiles(full_name)').order('subject_name'),
        supabase.from('announcements').select('id,title,body,audience_classroom_id,published_at,expires_at,classrooms(grade,section),profiles(full_name)').order('created_at',{ascending:false}).limit(50),
      ]);
      for (const result of [years, terms, classes, rooms, schedules, teachers, assignments, announcements]) if (result.error) throw result.error;
      window.academicData = { years: years.data, terms: terms.data, classes: classes.data, rooms: rooms.data, schedules: schedules.data, teachers: teachers.data };
      populatePlacementOptions(document.getElementById('role').value, placementSelect.value);
      const yearsById = new Map(years.data.map(year=>[year.id,year.name]));
      renderTeacherAssignments(assignments.data, schedules.data, yearsById);
      renderAnnouncements(announcements.data);
      const itemRow = (type,id,label,detail='') => `<div style="display:flex;justify-content:space-between;align-items:center;gap:8px;padding:7px 0;border-bottom:1px solid #e2e8f0"><span><b>${esc(label)}</b>${detail?`<small style="display:block;color:#526052;margin-top:2px">${esc(detail)}</small>`:''}</span><span><button class="mini" data-edit-academic="${type}:${esc(id)}" title="Edit">Edit</button><button class="mini danger" data-delete-academic="${type}:${esc(id)}" title="Hapus">Hapus</button></span></div>`;
      document.getElementById('academicSummary').innerHTML = `<b>${years.data.length}</b> tahun ajaran · <b>${terms.data.length}</b> semester · <b>${classes.data.length}</b> rombel · <b>${rooms.data.length}</b> ruang · <b>${schedules.data.length}</b> jadwal<br><span style="display:block;margin-top:6px">Tahun aktif: ${esc(years.data.find(x=>x.is_current)?.name||'belum ditentukan')}</span><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:14px;margin-top:14px"><div><b>Tahun ajaran</b>${years.data.map(x=>itemRow('year',x.id,x.name,x.is_current?'Aktif':'')).join('')||'—'}</div><div><b>Semester</b>${terms.data.map(x=>itemRow('term',x.id,`${x.academic_years?.name||yearsById.get(x.academic_year_id)||''} · ${x.period}`,`${x.starts_on||'tanggal belum diatur'} – ${x.ends_on||'tanggal belum diatur'}`)).join('')||'—'}</div><div><b>Rombel</b>${classes.data.map(x=>itemRow('class',x.id,`Kelas ${x.grade}${x.section}`,yearsById.get(x.school_year_id)||'')).join('')||'—'}</div><div><b>Ruang</b>${rooms.data.map(x=>itemRow('room',x.id,x.name)).join('')||'—'}</div></div><div style="margin-top:16px;font-weight:800;color:#111c2d">Jadwal terdaftar</div>${schedules.data.length ? schedules.data.map(row=>`<div style="display:flex;justify-content:space-between;gap:10px;padding:8px 0;border-bottom:1px solid #e2e8f0"><span>${dayNames[row.weekday]||'Hari'} · Kelas ${row.classrooms?.grade||''}${esc(row.classrooms?.section||'')} · ${esc(row.subject_name)} · ${esc(row.starts_at?.slice(0,5))}–${esc(row.ends_at?.slice(0,5))} · ${esc(row.profiles?.full_name||'Guru belum dipilih')} · ${esc(row.rooms?.name||'Tanpa ruang')} · ${esc(terms.data.find(t=>t.id===row.term_id)?.academic_years?.name||'')} ${esc(terms.data.find(t=>t.id===row.term_id)?.period||'')}</span><span><button class="mini" data-edit-schedule="${esc(row.id)}" title="Edit jadwal">Edit</button><button class="mini danger" data-delete-schedule="${esc(row.id)}" title="Hapus jadwal">Hapus</button></span></div>`).join('') : '<div style="margin-top:6px">Belum ada jadwal.</div>'}`;
      const summaryBox = document.getElementById('academicSummary');
      const currentYear = years.data.find((year) => year.is_current)?.name || 'Belum diatur';
      summaryBox.insertAdjacentHTML('afterbegin', `<div class="academic-metrics"><div><span class="icon">event</span><b>${years.data.length}</b><small>Tahun ajaran</small></div><div><span class="icon">date_range</span><b>${terms.data.length}</b><small>Semester</small></div><div><span class="icon">groups</span><b>${classes.data.length}</b><small>Rombel</small></div><div><span class="icon">meeting_room</span><b>${rooms.data.length}</b><small>Ruang</small></div><div><span class="icon">calendar_month</span><b>${schedules.data.length}</b><small>Jadwal</small></div></div><div class="academic-current-year"><span class="icon">check_circle</span><span>Tahun ajaran aktif</span><b>${esc(currentYear)}</b></div>`);
      let summaryNode = summaryBox.querySelector('.academic-current-year').nextSibling;
      while (summaryNode && !(summaryNode.nodeType === 1 && summaryNode.tagName === 'DIV' && summaryNode.style.display === 'grid')) {
        const nextNode = summaryNode.nextSibling;
        summaryNode.remove();
        summaryNode = nextNode;
      }
      const academicGrid = [...summaryBox.children].find((element) => element.tagName === 'DIV' && element.style.display === 'grid');
      academicGrid?.classList.add('academic-data-grid');
      academicGrid?.querySelectorAll(':scope > div').forEach((section) => {
        section.classList.add('academic-data-section');
        section.querySelectorAll(':scope > div').forEach((row) => row.classList.add('academic-data-row'));
      });
      document.querySelectorAll('#academicAdmin .actions .btn').forEach((button) => {
        const icons = { yearAdd: 'add_circle', yearActivate: 'toggle_on', termAdd: 'date_range', classAdd: 'groups', roomAdd: 'meeting_room', scheduleAdd: 'calendar_add_on' };
        const icon = icons[button.id];
        if (icon && !button.querySelector('.icon')) button.insertAdjacentHTML('afterbegin', `<span class="icon">${icon}</span>`);
      });
      document.querySelectorAll('[data-delete-schedule]').forEach(button=>button.onclick=()=>run(async()=>{if(!await openConfirm('Hapus jadwal?', 'Jadwal ini akan dihapus dari kalender kelas.', 'Hapus jadwal'))return;const {error}=await supabase.from('schedule_entries').delete().eq('id',button.dataset.deleteSchedule);if(error)throw error;}));
      document.querySelectorAll('[data-edit-schedule]').forEach(button=>button.onclick=()=>run(async()=>{
        const row=schedules.data.find(item=>item.id===button.dataset.editSchedule);if(!row)return;
        const fields=await openWeeklyScheduleForm({terms:terms.data,classes:classes.data,rooms:rooms.data,teachers:teachers.data,initialEntry:row});
        if(!fields)return;
        if(fields.delete){if(!await openConfirm('Hapus jadwal?', 'Jadwal ini akan dihapus dari kalender kelas.', 'Hapus jadwal'))return;const {error}=await supabase.from('schedule_entries').delete().eq('id',fields.delete.id);if(error)throw error;return;}
        const term=terms.data.find(x=>x.id===fields.term_id),classroom=classes.data.find(x=>x.id===fields.classroom_id),teacher=teachers.data.find(x=>x.id===fields.teacher_id),room=rooms.data.find(x=>x.id===fields.room_id);
        if(!term||!classroom||!teacher)throw new Error('Pilih semester, rombel, dan guru yang tersedia.');
        const weekday=Number(fields.weekday),subject_name=fields.subject_name.trim(),starts_at=fields.starts_at,ends_at=fields.ends_at;
        validTimeRange(starts_at,ends_at);
        await ensureNoScheduleOverlap({term_id:term.id,classroom_id:classroom.id,room_id:room?.id,teacher_id:teacher.id,subject_name,weekday,starts_at,ends_at,excludeId:row.id});
        const {error:assignmentError}=await supabase.from('teacher_assignments').upsert({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name},{onConflict:'teacher_id,classroom_id,subject_name'});if(assignmentError)throw assignmentError;
        const {error}=await supabase.from('schedule_entries').update({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name,weekday,starts_at,ends_at,room_id:room?.id||null}).eq('id',row.id);if(error)throw error;
      }));
      document.querySelectorAll('[data-edit-academic]').forEach(button=>button.onclick=()=>run(async()=>{
        const [type,id]=button.dataset.editAcademic.split(':');
        if(type==='year'){const row=years.data.find(x=>x.id===id);const fields=await openForm({title:'Ubah tahun ajaran',fields:[{name:'name',label:'Nama tahun ajaran',value:row.name,required:true,full:true}],submitText:'Simpan perubahan'});if(!fields)return;const name=fields.name.trim();if(!/^\d{4}\/\d{4}$/.test(name))throw new Error('Gunakan format seperti 2026/2027.');const {error}=await supabase.from('academic_years').update({name}).eq('id',id);if(error)throw error;}
        if(type==='term'){const row=terms.data.find(x=>x.id===id);const fields=await openForm({title:'Atur tanggal semester',fields:[{name:'starts_on',label:'Tanggal mulai',type:'date',value:row.starts_on||''},{name:'ends_on',label:'Tanggal selesai',type:'date',value:row.ends_on||''}],submitText:'Simpan tanggal'});if(!fields)return;const starts_on=fields.starts_on||null,ends_on=fields.ends_on||null;if(starts_on&&ends_on&&starts_on>ends_on)throw new Error('Tanggal selesai harus setelah tanggal mulai.');const {error}=await supabase.from('terms').update({starts_on,ends_on}).eq('id',id);if(error)throw error;}
        if(type==='class'){const row=classes.data.find(x=>x.id===id);const fields=await openForm({title:'Ubah rombel',fields:[{name:'grade',label:'Tingkat kelas',type:'number',min:1,max:6,step:1,value:String(row.grade),required:true},{name:'section',label:'Nama rombel',value:row.section,required:true}],submitText:'Simpan perubahan'});if(!fields)return;const grade=Number(fields.grade),section=fields.section.trim().toUpperCase();if(!Number.isInteger(grade)||grade<1||grade>6||!/^[A-Z0-9]{1,8}$/.test(section))throw new Error('Periksa tingkat kelas dan nama rombel.');const {error}=await supabase.from('classrooms').update({grade,section,name:`Kelas ${grade}${section}`}).eq('id',id);if(error)throw error;}
        if(type==='room'){const row=rooms.data.find(x=>x.id===id);const fields=await openForm({title:'Ubah ruang',fields:[{name:'name',label:'Nama ruang',value:row.name,required:true,full:true}],submitText:'Simpan perubahan'});if(!fields)return;const name=fields.name.trim();const {error}=await supabase.from('rooms').update({name}).eq('id',id);if(error)throw error;}
      }));
      document.querySelectorAll('[data-delete-academic]').forEach(button=>button.onclick=()=>run(async()=>{
        const [type,id]=button.dataset.deleteAcademic.split(':');const tables={year:'academic_years',term:'terms',class:'classrooms',room:'rooms'};const table=tables[type];if(!table)return;
        if(!await openConfirm('Hapus data akademik?', 'Data yang masih dipakai jadwal atau aktivitas belajar tidak dapat dihapus.', 'Hapus data'))return;
        const {error}=await supabase.from(table).delete().eq('id',id);if(error)throw new Error(`Data tidak dapat dihapus karena masih digunakan atau ada kendala database: ${backendError(error)}`);
      }));
    }
    const listRow = (title, detail, buttons) => {
      const row = document.createElement('div');
      row.style.cssText = 'display:flex;justify-content:space-between;align-items:center;gap:8px;padding:8px 0;border-bottom:1px solid #e2e8f0';
      const text = document.createElement('span');
      const heading = document.createElement('b');
      heading.textContent = title;
      const small = document.createElement('small');
      small.style.cssText = 'display:block;color:#526052;margin-top:2px';
      small.textContent = detail;
      text.append(heading, small);
      const actions = document.createElement('span');
      for (const item of buttons) {
        const button = document.createElement('button');
        button.type = 'button';
        button.className = item.danger ? 'mini danger' : 'mini';
        button.textContent = item.label;
        button.onclick = () => run(item.action);
        actions.append(button);
      }
      row.append(text, actions);
      return row;
    };
    function renderTeacherAssignments(rows, schedules, yearsById) {
      const host = document.getElementById('teacherAssignmentList');
      const key = (row) => `${row.teacher_id}:${row.classroom_id}:${row.subject_name.trim().toLowerCase()}`;
      const scheduled = new Set(schedules.filter((row) => row.teacher_id).map(key));
      host.replaceChildren(...rows.map((row) => listRow(
        `${row.profiles?.full_name || 'Guru'} · ${row.subject_name}`,
        `Kelas ${row.classrooms?.grade ?? ''}${row.classrooms?.section ?? ''} · ${yearsById.get(row.classrooms?.school_year_id) || ''}${scheduled.has(key(row)) ? '' : ' · tidak ada di jadwal'}`,
        [{ label: 'Cabut', danger: true, action: async () => {
          if (scheduled.has(key(row))) throw new Error('Guru ini masih ada di jadwal mapel tersebut. Ubah jadwalnya terlebih dahulu.');
          if (!await openConfirm('Cabut penugasan guru?', `${row.profiles?.full_name || 'Guru'} tidak dapat lagi mengakses ${row.subject_name} di rombel ini. Data yang sudah ada tetap tersimpan.`, 'Cabut akses')) return;
          const { error } = await supabase.from('teacher_assignments').delete().eq('id', row.id);
          if (error) throw error;
        } }],
      )));
      if (!rows.length) host.textContent = 'Belum ada penugasan guru.';
    }
    async function editAnnouncement(row) {
      const classes = activeYearClasses();
      const options = [{ value: '', label: 'Seluruh warga sekolah' }, ...classes.map((item) => ({ value: item.id, label: `Kelas ${item.grade}${item.section}` }))];
      if (row?.audience_classroom_id && !options.some((item) => item.value === row.audience_classroom_id)) {
        options.push({ value: row.audience_classroom_id, label: `Kelas ${row.classrooms?.grade ?? ''}${row.classrooms?.section ?? ''}` });
      }
      const expires = row?.expires_at ? new Date(row.expires_at) : null;
      const localDate = expires ? `${expires.getFullYear()}-${String(expires.getMonth() + 1).padStart(2, '0')}-${String(expires.getDate()).padStart(2, '0')}` : '';
      const fields = await openForm({ title: row ? 'Ubah pengumuman' : 'Buat pengumuman', description: 'Pengumuman langsung tampil setelah disimpan.', fields: [
        { name: 'title', label: 'Judul', value: row?.title, required: true, full: true },
        { name: 'body', label: 'Isi pengumuman', type: 'textarea', value: row?.body, required: true, full: true },
        { name: 'audience', label: 'Penerima', type: 'select', value: row?.audience_classroom_id ?? '', options },
        { name: 'expires_on', label: 'Berakhir pada', type: 'date', value: localDate, hint: 'Opsional.' },
      ], submitText: row ? 'Simpan perubahan' : 'Terbitkan' });
      if (!fields) return;
      const title = fields.title.trim(), body = fields.body.trim();
      if (!title || !body) throw new Error('Judul dan isi pengumuman wajib diisi.');
      const published_at = row?.published_at ?? new Date().toISOString();
      const expires_at = fields.expires_on ? new Date(`${fields.expires_on}T23:59:00`).toISOString() : null;
      if (expires_at && expires_at < published_at) throw new Error('Tanggal berakhir harus setelah pengumuman terbit.');
      const payload = { title, body, audience_classroom_id: fields.audience || null, published_at, expires_at };
      if (row) {
        const { error } = await supabase.from('announcements').update(payload).eq('id', row.id);
        if (error) throw error;
      } else {
        const { data: { session } } = await supabase.auth.getSession();
        const { error } = await supabase.from('announcements').insert({ ...payload, author_id: session.user.id });
        if (error) throw error;
      }
    }
    function renderAnnouncements(rows) {
      const host = document.getElementById('announcementList');
      host.replaceChildren(...rows.map((row) => listRow(
        row.title,
        `${row.audience_classroom_id ? `Kelas ${row.classrooms?.grade ?? ''}${row.classrooms?.section ?? ''}` : 'Seluruh sekolah'} · ${row.profiles?.full_name || 'Sekolah'}${row.expires_at && new Date(row.expires_at) < new Date() ? ' · sudah berakhir' : ''}`,
        [
          { label: 'Edit', action: () => editAnnouncement(row) },
          { label: 'Hapus', danger: true, action: async () => {
            if (!await openConfirm('Hapus pengumuman?', `"${row.title}" tidak akan tampil lagi.`, 'Hapus')) return;
            const { error } = await supabase.from('announcements').delete().eq('id', row.id);
            if (error) throw error;
          } },
        ],
      )));
      if (!rows.length) host.textContent = 'Belum ada pengumuman.';
    }
    document.getElementById('announcementAdd').onclick = () => run(() => editAnnouncement(null));
    document.getElementById('secureLogins').onclick = () => run(async () => {
      let total = 0, remaining = 0;
      do {
        const result = await callAdmin('secure_logins');
        total += result.secured;
        remaining = result.remaining;
        window.toast(`${total} akun diamankan, ${remaining} tersisa.`);
      } while (remaining > 0);
    });
    const run = async (task) => { errorBox().textContent=''; try { await task(); await refresh(); } catch(error) { fail(error); } };
    const validDate = (value) => {
      if(!value)return true;
      if(!/^\d{4}-\d{2}-\d{2}$/.test(value))return false;
      const parsed=new Date(`${value}T00:00:00Z`);
      return !Number.isNaN(parsed.valueOf())&&parsed.toISOString().slice(0,10)===value;
    };
    const validTimeRange = (start, end) => {
      const pattern=/^(?:[01]\d|2[0-3]):[0-5]\d$/;
      if(!pattern.test(start||'')||!pattern.test(end||'')) throw new Error('Jam harus menggunakan format HH:MM, misalnya 07:30.');
      const minutes=(value)=>Number(value.slice(0,2))*60+Number(value.slice(3,5));
      if(minutes(end)<=minutes(start)) throw new Error('Jam selesai harus setelah jam mulai.');
    };
    async function ensureNoScheduleOverlap({term_id,classroom_id,room_id,teacher_id,subject_name,weekday,starts_at,ends_at,excludeId}) {
      const {data,error}=await supabase.from('schedule_entries').select('id,starts_at,ends_at,classroom_id,room_id,teacher_id,subject_name').eq('term_id',term_id).eq('weekday',weekday);
      if(error)throw error;
      const toMinutes=(value)=>Number(String(value).slice(0,2))*60+Number(String(value).slice(3,5));
      const overlaps=(data||[]).filter(row=>row.id!==excludeId&&toMinutes(starts_at)<toMinutes(row.ends_at)&&toMinutes(ends_at)>toMinutes(row.starts_at));
      if(overlaps.some(row=>row.classroom_id===classroom_id))throw new Error('Jadwal bertabrakan dengan jadwal lain pada rombel dan hari tersebut.');
      const isBreak=(value)=>String(value||'').trim().toLowerCase()==='istirahat';
      if(isBreak(subject_name))return;
      if(teacher_id&&overlaps.some(row=>row.teacher_id===teacher_id&&!isBreak(row.subject_name)))throw new Error('Guru tersebut sudah mengajar di rombel lain pada jam yang sama.');
      if(room_id&&overlaps.some(row=>row.room_id===room_id&&!isBreak(row.subject_name)))throw new Error('Ruang tersebut sudah dipakai pada jam yang sama.');
    }
    document.getElementById('yearAdd').onclick = () => run(async () => {
      const fields=await openForm({title:'Tambah tahun ajaran',description:'Tambahkan periode akademik untuk semester dan rombel sekolah.',fields:[{name:'name',label:'Nama tahun ajaran',placeholder:'2026/2027',required:true,full:true},{name:'is_current',label:'Status',type:'select',value:'true',options:[{value:'true',label:'Jadikan tahun aktif'},{value:'false',label:'Simpan sebagai nonaktif'}]}],submitText:'Simpan tahun'});
      if(!fields)return;
      const name=fields.name.trim();if(!/^\d{4}\/\d{4}$/.test(name))throw new Error('Gunakan format tahun ajaran seperti 2026/2027.');
      const is_current=fields.is_current==='true';
      const {data:year,error}=await supabase.from('academic_years').insert({name,is_current:false}).select('id').single();if(error)throw error;
      if(is_current){const {error:activateError}=await supabase.rpc('set_current_academic_year',{p_year_id:year.id});if(activateError)throw activateError;}
    });
    document.getElementById('yearActivate').onclick = () => run(async () => {
      const years=window.academicData.years;if(!years.length)throw new Error('Belum ada tahun ajaran.');
      const fields=await openForm({title:'Aktifkan tahun ajaran',description:'Pilih periode yang digunakan sebagai tahun ajaran aktif.',fields:[{name:'year_id',label:'Tahun ajaran',type:'select',value:years.find(x=>x.is_current)?.id||years[0].id,options:years.map(x=>({value:x.id,label:`${x.name}${x.is_current?' · Aktif':''}`}))}],submitText:'Aktifkan'});
      if(!fields)return;
      const {error}=await supabase.rpc('set_current_academic_year',{p_year_id:fields.year_id});if(error)throw error;
    });
    document.getElementById('termAdd').onclick = () => run(async () => {
      const years = window.academicData.years; if (!years.length) throw new Error('Buat tahun ajaran terlebih dahulu.');
      const fields=await openForm({title:'Tambah semester',description:'Tentukan tahun ajaran dan rentang waktu semester.',fields:[{name:'academic_year_id',label:'Tahun ajaran',type:'select',value:years.find(x=>x.is_current)?.id||years[0].id,options:years.map(x=>({value:x.id,label:`${x.name}${x.is_current?' · Aktif':''}`}))},{name:'period',label:'Semester',type:'select',value:'ganjil',options:[{value:'ganjil',label:'Ganjil'},{value:'genap',label:'Genap'}]},{name:'starts_on',label:'Tanggal mulai',type:'date',hint:'Opsional.'},{name:'ends_on',label:'Tanggal selesai',type:'date',hint:'Opsional.'}],submitText:'Simpan semester'});
      if(!fields)return;
      const starts_on=fields.starts_on||null,ends_on=fields.ends_on||null;
      if(starts_on&&ends_on&&starts_on>ends_on)throw new Error('Tanggal selesai harus setelah tanggal mulai.');
      const {error}=await supabase.from('terms').insert({academic_year_id:fields.academic_year_id,period:fields.period,starts_on,ends_on});if(error)throw error;
    });
    document.getElementById('classAdd').onclick = () => run(async () => {
      const years = window.academicData.years; if (!years.length) throw new Error('Buat tahun ajaran terlebih dahulu.');
      const fields=await openForm({title:'Tambah rombel',description:'Buat rombongan belajar pada tahun ajaran yang dipilih.',fields:[{name:'school_year_id',label:'Tahun ajaran',type:'select',value:years.find(x=>x.is_current)?.id||years[0].id,options:years.map(x=>({value:x.id,label:`${x.name}${x.is_current?' · Aktif':''}`}))},{name:'grade',label:'Tingkat kelas',type:'number',min:1,max:6,step:1,value:'4',required:true},{name:'section',label:'Nama rombel',placeholder:'A',value:'A',required:true,hint:'Contoh: A atau B'}],submitText:'Simpan rombel'});
      if(!fields)return;
      const year=years.find(x=>x.id===fields.school_year_id);
      const grade=Number(fields.grade);
      const section=fields.section.trim().toUpperCase();
      if(!Number.isInteger(grade)||grade<1||grade>6)throw new Error('Tingkat kelas harus antara 1 sampai 6.');
      if(!/^[A-Z0-9]{1,8}$/.test(section))throw new Error('Nama rombel gunakan 1–8 huruf atau angka.');
      const { error } = await supabase.from('classrooms').insert({name:`Kelas ${grade}${section}`,grade,section,school_year_id:year.id}); if(error) throw error;
    });
    document.getElementById('roomAdd').onclick = () => run(async () => {
      const fields=await openForm({title:'Tambah ruang',description:'Daftarkan ruang belajar agar dapat digunakan pada jadwal.',fields:[{name:'name',label:'Nama ruang',placeholder:'Ruang 4A',required:true,full:true},{name:'capacity',label:'Kapasitas',type:'number',min:1,step:1,hint:'Opsional. Isi jumlah maksimum siswa.'}],submitText:'Simpan ruang'});
      if(!fields)return;
      const name=fields.name.trim(),capacity=fields.capacity?Number(fields.capacity):null;
      if(capacity!==null&&(!Number.isInteger(capacity)||capacity<1))throw new Error('Kapasitas ruang harus bilangan bulat positif.');
      const { error } = await supabase.from('rooms').insert({name,capacity}); if(error) throw error;
    });
    function openWeeklyScheduleForm({terms, classes, rooms, teachers, initialEntry = null}) {
      return new Promise((resolve) => {
        const dialog = document.createElement('dialog');
        dialog.className = 'academic-dialog weekly-schedule-dialog';
        const options = (items, label) => items.map((item) => `<option value="${esc(item.id)}">${esc(label(item))}</option>`).join('');
        dialog.innerHTML = `<form class="academic-form weekly-schedule-form"><div class="academic-form-mark"><span class="icon">calendar_month</span></div><h2>${initialEntry ? 'Ubah jadwal pelajaran' : 'Tambah jadwal pelajaran'}</h2><p>${initialEntry ? 'Perbarui sesi atau hapus jadwal ini.' : 'Pilih hari, lalu tambahkan sesi pelajaran seperti kartu jadwal.'}</p><div class="academic-fields weekly-schedule-context"><label class="academic-field"><span>Semester</span><select name="term_id" required>${options(terms, (item) => `${item.academic_years?.name || ''} · ${item.period}`)}</select></label><label class="academic-field"><span>Rombel</span><select name="classroom_id" required>${options(classes, (item) => `Kelas ${item.grade}${item.section}`)}</select></label></div><nav class="weekly-day-tabs" role="tablist" aria-label="Pilih hari"></nav><section class="weekly-day-panel"><div class="weekly-day-heading"><div><span class="eyebrow">JADWAL HARI</span><h3 class="weekly-current-day"></h3></div><button class="btn weekly-add" data-add-day type="button"><span class="icon">add</span>Tambah sesi</button></div><div class="weekly-session-list"></div></section><div class="weekly-form-error" role="alert"></div><div class="academic-form-actions"><button type="button" class="btn weekly-cancel">Batal</button><button type="submit" class="btn primary">${initialEntry ? 'Simpan perubahan' : 'Simpan semua jadwal'}</button></div></form>`;
        const form = dialog.querySelector('form');
        const sessionList = dialog.querySelector('.weekly-session-list');
        const errorBox = dialog.querySelector('.weekly-form-error');
        const days = dayNames.slice(1, 6);
        let activeDay = initialEntry ? Number(initialEntry.weekday) : 1;
        if (initialEntry) {
          form.elements.term_id.value = initialEntry.term_id;
          form.elements.classroom_id.value = initialEntry.classroom_id;
        }
        const to24HourTime = (value) => {
          const match = String(value || '').trim().match(/^(\d{1,2}):(\d{2})(?:\s*([ap])\.?m\.?)?$/i);
          if (!match) return value;
          let hour = Number(match[1]);
          const marker = match[3]?.toLowerCase();
          if (marker) {
            if (hour < 1 || hour > 12) return value;
            hour = hour % 12 + (marker === 'p' ? 12 : 0);
          }
          return `${String(hour).padStart(2, '0')}:${match[2]}`;
        };
        const teacherOptions = `<option value="">Pilih guru</option>${options(teachers, (item) => item.full_name)}`;
        const roomOptions = `<option value="">Tanpa ruang</option>${options(rooms, (item) => item.name)}`;
        const refreshDay = () => {
          form.querySelector('.weekly-current-day').textContent = days[activeDay - 1];
          form.querySelectorAll('[data-day-tab]').forEach((tab) => {
            const selected = Number(tab.dataset.dayTab) === activeDay;
            tab.classList.toggle('active', selected);
            tab.setAttribute('aria-selected', String(selected));
          });
          sessionList.querySelectorAll('[data-weekday]').forEach((row) => {
            row.hidden = Number(row.dataset.weekday) !== activeDay;
          });
          const dayRows = [...sessionList.querySelectorAll('[data-weekday]')].filter((row) => Number(row.dataset.weekday) === activeDay);
          dayRows.forEach((row) => row.classList.remove('show-empty'));
          if (!dayRows.some((row) => row.classList.contains('is-filled'))) dayRows[0]?.classList.add('show-empty');
        };
        const addRow = (weekday) => {
          const row = document.createElement('article');
          row.className = 'weekly-session-card';
          row.dataset.weekday = String(weekday);
          row.innerHTML = `<div class="weekly-session-top"><label class="weekly-session-subject"><span>Mata pelajaran</span><input data-subject maxlength="120" placeholder="Contoh: Matematika"></label><button class="mini weekly-remove" type="button" title="Hapus sesi">Hapus</button></div><div class="weekly-session-meta"><label><span>Guru pengampu</span><select data-teacher>${teacherOptions}</select></label><label><span>Ruang</span><select data-room>${roomOptions}</select></label></div><div class="weekly-time-range"><label><span>Mulai</span><input data-start type="time" step="60"></label><span class="weekly-time-arrow icon">arrow_forward</span><label><span>Selesai</span><input data-end type="time" step="60"></label></div>`;
          if (initialEntry) {
            row.dataset.originalEntry = 'true';
            row.querySelector('[data-subject]').value = initialEntry.subject_name;
            row.querySelector('[data-teacher]').value = initialEntry.teacher_id;
            row.querySelector('[data-room]').value = initialEntry.room_id || '';
            row.querySelector('[data-start]').value = initialEntry.starts_at?.slice(0, 5) || '';
            row.querySelector('[data-end]').value = initialEntry.ends_at?.slice(0, 5) || '';
            row.classList.add('is-filled');
          }
          row.querySelectorAll('input, select').forEach((field) => {
            const updateFilledState = () => {
              const filled = Boolean(row.querySelector('[data-subject]').value.trim() || row.querySelector('[data-start]').value || row.querySelector('[data-end]').value || row.querySelector('[data-teacher]').value || row.querySelector('[data-room]').value);
              row.classList.toggle('is-filled', filled);
              const dayRows = [...sessionList.querySelectorAll('[data-weekday]')].filter((item) => item.dataset.weekday === row.dataset.weekday);
              dayRows.forEach((item) => item.classList.remove('show-empty'));
              if (!dayRows.some((item) => item.classList.contains('is-filled'))) dayRows[0]?.classList.add('show-empty');
            };
            field.addEventListener('input', updateFilledState);
            field.addEventListener('change', updateFilledState);
          });
          const sameDayRows = [...sessionList.querySelectorAll('[data-weekday]')].filter((item) => Number(item.dataset.weekday) === weekday);
          const lastSameDayRow = sameDayRows.at(-1);
          if (lastSameDayRow) lastSameDayRow.after(row);
          else sessionList.append(row);
          activeDay = weekday;
          refreshDay();
        };
        const tabs = form.querySelector('.weekly-day-tabs');
        tabs.innerHTML = days.map((name, index) => `<button type="button" role="tab" data-day-tab="${index + 1}" aria-selected="false">${name}</button>`).join('');
        tabs.addEventListener('click', (event) => {
          const tab = event.target.closest('[data-day-tab]');
          if (!tab) return;
          activeDay = Number(tab.dataset.dayTab);
          refreshDay();
        });
        form.querySelector('[data-add-day]').onclick = () => addRow(activeDay);
        if (initialEntry) addRow(activeDay);
        else for (let weekday = 1; weekday <= 5; weekday++) addRow(weekday);
        sessionList.addEventListener('click', (event) => {
          const button = event.target.closest('.weekly-remove');
          if (!button) return;
          const row = button.closest('[data-weekday]');
          if (row.dataset.originalEntry === 'true') {
            dialog.close();
            dialog.remove();
            resolve({delete: initialEntry});
            return;
          }
          const sameDay = [...sessionList.querySelectorAll('[data-weekday]')].filter((item) => item.dataset.weekday === row.dataset.weekday);
          if (sameDay.length === 1 && !initialEntry) {
            row.querySelectorAll('input').forEach((input) => { input.value = ''; });
            row.querySelector('[data-teacher]').value = '';
            row.querySelector('[data-room]').value = '';
            row.classList.remove('is-filled');
            row.classList.add('show-empty');
          } else row.remove();
        });
        dialog.querySelector('.weekly-cancel').onclick = () => {
          dialog.close();
          dialog.remove();
          resolve(null);
        };
        dialog.addEventListener('cancel', (event) => {
          event.preventDefault();
          dialog.querySelector('.weekly-cancel').click();
        });
        form.addEventListener('submit', (event) => {
          event.preventDefault();
          errorBox.textContent = '';
          const allEntries = [...sessionList.querySelectorAll('[data-weekday]')].map((row) => ({
            weekday: Number(row.dataset.weekday),
            subject_name: row.querySelector('[data-subject]').value.trim(),
            starts_at: to24HourTime(row.querySelector('[data-start]').value),
            ends_at: to24HourTime(row.querySelector('[data-end]').value),
            teacher_id: row.querySelector('[data-teacher]').value,
            room_id: row.querySelector('[data-room]').value || null,
          }));
          const entries = allEntries.filter((entry) =>
            entry.subject_name || entry.starts_at || entry.ends_at || entry.teacher_id || entry.room_id,
          );
          if (!entries.length) {
            errorBox.textContent = 'Isi minimal satu sesi jadwal.';
            return;
          }
          const minutes = (value) => Number(value.slice(0, 2)) * 60 + Number(value.slice(3, 5));
          for (const entry of entries) {
            if (!entry.subject_name || !entry.starts_at || !entry.ends_at || !entry.teacher_id) {
              errorBox.textContent = `Lengkapi mata pelajaran, jam, dan guru untuk hari ${days[entry.weekday - 1]}.`;
              return;
            }
            try { validTimeRange(entry.starts_at, entry.ends_at); }
            catch (error) { errorBox.textContent = `${days[entry.weekday - 1]}: ${error.message}`; return; }
          }
          for (let index = 0; index < entries.length; index++) {
            for (let otherIndex = index + 1; otherIndex < entries.length; otherIndex++) {
              const entry = entries[index], other = entries[otherIndex];
              if (entry.weekday === other.weekday && minutes(entry.starts_at) < minutes(other.ends_at) && minutes(entry.ends_at) > minutes(other.starts_at)) {
                errorBox.textContent = `Jam pada hari ${days[entry.weekday - 1]} bertabrakan. Periksa sesi ${entry.starts_at}–${entry.ends_at} dan ${other.starts_at}–${other.ends_at}.`;
                return;
              }
            }
          }
          const result = {
            edit: initialEntry,
            term_id: form.elements.term_id.value,
            classroom_id: form.elements.classroom_id.value,
            weekday: initialEntry ? activeDay : undefined,
            subject_name: initialEntry ? entries[0].subject_name : undefined,
            teacher_id: initialEntry ? entries[0].teacher_id : undefined,
            starts_at: initialEntry ? entries[0].starts_at : undefined,
            ends_at: initialEntry ? entries[0].ends_at : undefined,
            room_id: initialEntry ? entries[0].room_id : undefined,
            entries,
          };
          dialog.close();
          dialog.remove();
          resolve(result);
        });
        document.body.append(dialog);
        dialog.showModal();
      });
    }

    document.getElementById('scheduleAdd').onclick = () => run(async () => {
      const {terms, classes, rooms, teachers} = window.academicData;
      if (!terms.length || !classes.length) throw new Error('Siapkan semester dan rombel sebelum membuat jadwal.');
      if (!teachers.length) throw new Error('Belum ada akun guru aktif. Buat akun guru terlebih dahulu.');
      const weekly = await openWeeklyScheduleForm({terms, classes, rooms, teachers});
      if (!weekly) return;
        if (weekly.edit) {
          const term=terms.find(x=>x.id===weekly.term_id),classroom=classes.find(x=>x.id===weekly.classroom_id),teacher=teachers.find(x=>x.id===weekly.teacher_id),room=rooms.find(x=>x.id===weekly.room_id);
          if(!term||!classroom||!teacher)throw new Error('Pilih semester, rombel, dan guru yang tersedia.');
          validTimeRange(weekly.starts_at,weekly.ends_at);
          await ensureNoScheduleOverlap({term_id:term.id,classroom_id:classroom.id,room_id:room?.id,teacher_id:teacher.id,subject_name:weekly.subject_name,weekday:weekly.weekday,starts_at:weekly.starts_at,ends_at:weekly.ends_at,excludeId:weekly.edit.id});
          const {error:assignmentError}=await supabase.from('teacher_assignments').upsert({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name:weekly.subject_name},{onConflict:'teacher_id,classroom_id,subject_name'});if(assignmentError)throw assignmentError;
          const {error}=await supabase.from('schedule_entries').update({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name:weekly.subject_name,weekday:weekly.weekday,starts_at:weekly.starts_at,ends_at:weekly.ends_at,room_id:room?.id||null}).eq('id',weekly.edit.id);if(error)throw error;
          const additionalEntries=weekly.entries.slice(1).map(entry=>({...entry,term_id:term.id,classroom_id:classroom.id}));
          if(additionalEntries.length){
            await Promise.all(additionalEntries.map(entry=>ensureNoScheduleOverlap(entry)));
            const newAssignments=new Map(additionalEntries.map(entry=>[`${entry.teacher_id}:${entry.classroom_id}:${entry.subject_name}`,{term_id:entry.term_id,classroom_id:entry.classroom_id,teacher_id:entry.teacher_id,subject_name:entry.subject_name}]));
            const {error:newAssignmentError}=await supabase.from('teacher_assignments').upsert([...newAssignments.values()],{onConflict:'teacher_id,classroom_id,subject_name'});if(newAssignmentError)throw newAssignmentError;
            const {error:newScheduleError}=await supabase.from('schedule_entries').insert(additionalEntries);if(newScheduleError)throw newScheduleError;
          }
          return;
        }
        const entries = weekly.entries.map((entry) => ({...entry, term_id: weekly.term_id, classroom_id: weekly.classroom_id}));
      await Promise.all(entries.map((entry) => ensureNoScheduleOverlap({...entry})));
      const assignments = new Map();
      for (const entry of entries) {
        const key = `${entry.teacher_id}:${entry.classroom_id}:${entry.subject_name}`;
        assignments.set(key, {term_id: entry.term_id, classroom_id: entry.classroom_id, teacher_id: entry.teacher_id, subject_name: entry.subject_name});
      }
      const {error:assignmentError} = await supabase.from('teacher_assignments').upsert([...assignments.values()], {onConflict:'teacher_id,classroom_id,subject_name'});
      if (assignmentError) throw assignmentError;
      const {error} = await supabase.from('schedule_entries').insert(entries);
      if (error) throw error;
    });    await refresh();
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

  supabase.auth.getSession().then(({ data, error }) => {
    if (error) throw error;
    return enterAdmin(data.session);
  }).catch((error) => {
    document.getElementById('loginError').textContent = `Sesi admin gagal dipulihkan: ${backendError(error)}`;
  }).finally(() => {
    // Lapisan pemuatan berada di atas form login, jadi harus dilepas setelah sesi diperiksa.
    document.getElementById('adminStartup')?.remove();
  });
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
        showCredentialDialog(fields.identity_number, result.temporary_password);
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
        const confirmed = await window.openAdminConfirm('Nonaktifkan akun?', `Akun ${user.name} tidak dapat masuk lagi. Data dan riwayat belajar tetap disimpan.`, 'Nonaktifkan');
        if (!confirmed) return;
        await callAdmin('deactivate', { id: user.id });
        await fetchProfiles();
        window.toast('Akun dinonaktifkan.');
      } else if (button.dataset.action === 'reset_password') {
        const confirmed = await window.openAdminConfirm('Buat kredensial baru?', `Kredensial sementara untuk ${user.name} akan diganti.`, 'Buat kredensial');
        if (!confirmed) return;
        const result = await callAdmin('reset_password', { id: user.id });
        showCredentialDialog(user.identity, result.temporary_password);
      }
    } catch (error) {
      window.toast(backendError(error));
    }
  }, true);

  document.getElementById('exportBtn').addEventListener('click', (event) => {
    event.preventDefault();
    event.stopImmediatePropagation();
    const rows = window.users.map((user) => [
      user.name,
      user.identity,
      user.role,
      user.placement,
      user.status,
    ]);
    downloadCsv('pengguna-portal.csv', [['nama', 'identitas', 'peran', 'penempatan', 'status'], ...rows]);
  }, true);

  document.getElementById('importBtn').addEventListener('click', (event) => {
    event.preventDefault();
    event.stopImmediatePropagation();
    document.getElementById('importFile').click();
  }, true);
  document.getElementById('importFile').addEventListener('change', async (event) => {
    event.stopImmediatePropagation();
    const file = event.target.files[0];
    event.target.value = '';
    if (!file) return;
    try {
      const { users, errors } = readUserImport(await file.text(), {
        existingIdentities: window.users.map((user) => user.identity),
        classNames: activeYearClasses().map((item) => `Kelas ${item.grade}${item.section}`),
      });
      await importUsers(users, errors);
    } catch (error) {
      window.toast(backendError(error));
    }
  }, true);

  async function importUsers(users, errors) {
    const dialog = document.createElement('dialog');
    dialog.className = 'academic-dialog';
    dialog.innerHTML = `<div class="academic-form"><div class="academic-form-mark"><span class="icon">upload_file</span></div><h2>Impor pengguna</h2><p class="import-status" role="status"></p><p>Pastikan angka nol di depan NISN/NIP tidak hilang. Atur kolom identitas sebagai Teks di Excel.</p><pre class="import-errors" style="max-height:180px;overflow:auto;white-space:pre-wrap;font-size:12px;color:#b42318"></pre><div class="academic-form-actions"><button type="button" class="btn import-cancel">Batal</button><button type="button" class="btn primary import-run"></button></div></div>`;
    const status = dialog.querySelector('.import-status');
    const errorBox = dialog.querySelector('.import-errors');
    const cancel = dialog.querySelector('.import-cancel');
    const runButton = dialog.querySelector('.import-run');
    status.textContent = `${users.length} pengguna siap dibuat, ${errors.length} baris dilewati.`;
    errorBox.textContent = errors.join('\n');
    runButton.textContent = `Buat ${users.length} akun`;
    runButton.disabled = !users.length;
    let busy = false;
    let stopped = false;
    const credentials = [];
    const close = () => { dialog.close(); dialog.remove(); };
    dialog.addEventListener('cancel', (event) => event.preventDefault());
    cancel.onclick = () => { if (busy) stopped = true; else close(); };
    runButton.onclick = async () => {
      busy = true;
      runButton.disabled = true;
      cancel.textContent = 'Hentikan';
      const failures = [];
      for (const [index, user] of users.entries()) {
        if (stopped) break;
        status.textContent = `Membuat akun ${index + 1} dari ${users.length}. Jangan tutup halaman ini.`;
        try {
          const result = await callAdmin('create', user);
          credentials.push([user.full_name, user.identity_number, user.assignment_label, result.temporary_password]);
        } catch (error) {
          failures.push(`${user.full_name} (${user.identity_number}): ${backendError(error)}`);
        }
      }
      busy = false;
      status.textContent = `${credentials.length} akun dibuat, ${failures.length} gagal. Unduh sandi sementara sekarang karena tidak dapat ditampilkan lagi.`;
      errorBox.textContent = [...errors, ...failures].join('\n');
      cancel.textContent = 'Tutup';
      cancel.onclick = async () => {
        if (credentials.length && !downloaded && !await window.openAdminConfirm('Tutup tanpa mengunduh?', 'Sandi sementara akun yang baru dibuat tidak dapat ditampilkan lagi.', 'Tutup saja')) return;
        close();
      };
      let downloaded = false;
      runButton.textContent = 'Unduh sandi sementara';
      runButton.disabled = !credentials.length;
      runButton.onclick = () => {
        downloadCsv('sandi-sementara.csv', [['nama', 'identitas', 'penempatan', 'sandi_sementara'], ...credentials]);
        downloaded = true;
      };
      await fetchProfiles().catch((error) => window.toast(backendError(error)));
    };
    document.body.append(dialog);
    dialog.showModal();
  }

  const logoutButton = document.createElement('button');
  logoutButton.className = 'btn';
  logoutButton.textContent = 'Keluar';
  logoutButton.addEventListener('click', () => supabase.auth.signOut());
  document.querySelector('.admin-profile').append(logoutButton);
}
