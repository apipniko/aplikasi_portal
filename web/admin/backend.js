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

  const placementSelect = document.getElementById('placement');
  function populatePlacementOptions(role, selected = '') {
    const classes = window.academicData?.classes ?? [];
    const choices = role === 'Siswa'
      ? classes.map((item) => ({ value: `Kelas ${item.grade}${item.section}`, label: `Kelas ${item.grade}${item.section}` }))
      : role === 'Guru'
      ? [
          { value: 'Guru pengampu', label: 'Guru pengampu — atur mapel di Data Akademik' },
          ...classes.map((item) => ({ value: `Wali Kelas ${item.grade}${item.section}`, label: `Wali Kelas ${item.grade}${item.section}` })),
        ]
      : [{ value: 'Tata Usaha', label: 'Tata Usaha' }, { value: '', label: 'Tanpa penempatan khusus' }];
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
    await renderAcademicTools();
    document.querySelector('.profile-copy b').textContent = profile.full_name || 'Admin Portal';
    gate.remove();
    main.style.visibility = 'visible';
    return true;
  }

  async function renderAcademicTools() {
    const host = document.getElementById('academicAdmin');
    if (!host) return;
    host.innerHTML = `<div class="panel" style="padding:18px"><div class="eyebrow">Pengaturan sekolah</div><h2 style="margin:6px 0">Data Akademik</h2><p style="font-size:11px;color:#526052">Siapkan tahun ajaran, semester, rombel, ruang, dan jadwal untuk portal guru dan siswa.</p><div class="actions"><button class="btn" id="yearAdd">Tambah tahun ajaran</button><button class="btn" id="yearActivate">Aktifkan tahun</button><button class="btn" id="termAdd">Tambah semester</button><button class="btn" id="classAdd">Tambah rombel</button><button class="btn" id="roomAdd">Tambah ruang</button><button class="btn primary" id="scheduleAdd">Tambah jadwal</button></div><div id="academicSummary" style="margin-top:14px;font-size:11px;color:#526052">Memuat data akademik...</div><div id="academicError" role="status" style="margin-top:8px;color:#b42318;font-size:11px"></div></div>`;
    const errorBox = () => document.getElementById('academicError');
    const fail = (error) => { errorBox().textContent = backendError(error); };
    async function refresh() {
      const [years, terms, classes, rooms, schedules, teachers] = await Promise.all([
        supabase.from('academic_years').select('id,name,is_current').order('name'),
        supabase.from('terms').select('id,period,academic_year_id,starts_on,ends_on,academic_years(name)').order('period'),
        supabase.from('classrooms').select('id,name,grade,section,school_year_id').order('grade'),
        supabase.from('rooms').select('id,name').order('name'),
        supabase.from('schedule_entries').select('id,weekday,subject_name,starts_at,ends_at,term_id,classroom_id,teacher_id,room_id,classrooms(grade,section),rooms(name),profiles!schedule_entries_teacher_id_fkey(full_name)').order('weekday').order('starts_at'),
        supabase.from('profiles').select('id,full_name').eq('role','guru').eq('status','aktif').order('full_name'),
      ]);
      for (const result of [years, terms, classes, rooms, schedules, teachers]) if (result.error) throw result.error;
      window.academicData = { years: years.data, terms: terms.data, classes: classes.data, rooms: rooms.data, schedules: schedules.data, teachers: teachers.data };
      populatePlacementOptions(document.getElementById('role').value, placementSelect.value);
      const dayNames = ['','Senin','Selasa','Rabu','Kamis','Jumat','Sabtu'];
      const yearsById = new Map(years.data.map(year=>[year.id,year.name]));
      const itemRow = (type,id,label,detail='') => `<div style="display:flex;justify-content:space-between;align-items:center;gap:8px;padding:7px 0;border-bottom:1px solid #e2e8f0"><span><b>${esc(label)}</b>${detail?`<small style="display:block;color:#526052;margin-top:2px">${esc(detail)}</small>`:''}</span><span><button class="mini" data-edit-academic="${type}:${esc(id)}" title="Edit">Edit</button><button class="mini danger" data-delete-academic="${type}:${esc(id)}" title="Hapus">Hapus</button></span></div>`;
      document.getElementById('academicSummary').innerHTML = `<b>${years.data.length}</b> tahun ajaran · <b>${terms.data.length}</b> semester · <b>${classes.data.length}</b> rombel · <b>${rooms.data.length}</b> ruang · <b>${schedules.data.length}</b> jadwal<br><span style="display:block;margin-top:6px">Tahun aktif: ${esc(years.data.find(x=>x.is_current)?.name||'belum ditentukan')}</span><div style="display:grid;grid-template-columns:repeat(auto-fit,minmax(220px,1fr));gap:14px;margin-top:14px"><div><b>Tahun ajaran</b>${years.data.map(x=>itemRow('year',x.id,x.name,x.is_current?'Aktif':'')).join('')||'—'}</div><div><b>Semester</b>${terms.data.map(x=>itemRow('term',x.id,`${x.academic_years?.name||yearsById.get(x.academic_year_id)||''} · ${x.period}`,`${x.starts_on||'tanggal belum diatur'} – ${x.ends_on||'tanggal belum diatur'}`)).join('')||'—'}</div><div><b>Rombel</b>${classes.data.map(x=>itemRow('class',x.id,`Kelas ${x.grade}${x.section}`,yearsById.get(x.school_year_id)||'')).join('')||'—'}</div><div><b>Ruang</b>${rooms.data.map(x=>itemRow('room',x.id,x.name)).join('')||'—'}</div></div><div style="margin-top:16px;font-weight:800;color:#111c2d">Jadwal terdaftar</div>${schedules.data.length ? schedules.data.map(row=>`<div style="display:flex;justify-content:space-between;gap:10px;padding:8px 0;border-bottom:1px solid #e2e8f0"><span>${dayNames[row.weekday]||'Hari'} · Kelas ${row.classrooms?.grade||''}${esc(row.classrooms?.section||'')} · ${esc(row.subject_name)} · ${esc(row.starts_at)}–${esc(row.ends_at)} · ${esc(row.profiles?.full_name||'Guru belum dipilih')} · ${esc(row.rooms?.name||'Tanpa ruang')} · ${esc(terms.find(t=>t.id===row.term_id)?.academic_years?.name||'')} ${esc(terms.find(t=>t.id===row.term_id)?.period||'')}</span><span><button class="mini" data-edit-schedule="${esc(row.id)}" title="Edit jadwal">Edit</button><button class="mini danger" data-delete-schedule="${esc(row.id)}" title="Hapus jadwal">Hapus</button></span></div>`).join('') : '<div style="margin-top:6px">Belum ada jadwal.</div>'}`;
      document.querySelectorAll('[data-delete-schedule]').forEach(button=>button.onclick=()=>run(async()=>{if(!confirm('Hapus jadwal ini?'))return;const {error}=await supabase.from('schedule_entries').delete().eq('id',button.dataset.deleteSchedule);if(error)throw error;}));
      document.querySelectorAll('[data-edit-schedule]').forEach(button=>button.onclick=()=>run(async()=>{
        const row=schedules.data.find(item=>item.id===button.dataset.editSchedule);if(!row)return;
        const termChoice=prompt(`Semester (nomor):\n${terms.map((x,i)=>`${i+1}. ${x.academic_years?.name||''} ${x.period}`).join('\n')}`,String(Math.max(0,terms.findIndex(x=>x.id===row.term_id))+1));
        const classChoice=prompt(`Rombel (nomor):\n${classes.map((x,i)=>`${i+1}. Kelas ${x.grade}${x.section}`).join('\n')}`,String(Math.max(0,classes.findIndex(x=>x.id===row.classroom_id))+1));
        const term=terms[Number(termChoice)-1], classroom=classes[Number(classChoice)-1];if(!term||!classroom)return;
        const weekday=Number(prompt('Hari: 1 Senin, 2 Selasa, 3 Rabu, 4 Kamis, 5 Jumat, 6 Sabtu:',row.weekday));if(!Number.isInteger(weekday)||weekday<1||weekday>6)return;
        const subject_name=prompt('Mata pelajaran:',row.subject_name)?.trim();if(!subject_name)return;
        const teacherChoice=prompt(`Guru (nomor):\n${teachers.map((x,i)=>`${i+1}. ${x.full_name}`).join('\n')}`,String(Math.max(0,teachers.findIndex(x=>x.id===row.teacher_id))+1));const teacher=teachers[Number(teacherChoice)-1];if(!teacher)return;
        const starts_at=prompt('Mulai (HH:MM):',row.starts_at?.slice(0,5))?.trim();const ends_at=prompt('Selesai (HH:MM):',row.ends_at?.slice(0,5))?.trim();if(!starts_at||!ends_at)return;validTimeRange(starts_at,ends_at);
        const currentRoom=rooms.findIndex(x=>x.id===row.room_id);const roomChoice=rooms.length?prompt(`Ruang (nomor, kosong untuk tanpa ruang):\n${rooms.map((x,i)=>`${i+1}. ${x.name}`).join('\n')}`,currentRoom<0?'':String(currentRoom+1)):null;const room=roomChoice?rooms[Number(roomChoice)-1]:null;if(roomChoice&&!room)return;
        await ensureNoScheduleOverlap({term_id:term.id,classroom_id:classroom.id,room_id:room?.id,weekday,starts_at,ends_at,excludeId:row.id});
        const {error:assignmentError}=await supabase.from('teacher_assignments').upsert({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name},{onConflict:'teacher_id,classroom_id,subject_name'});if(assignmentError)throw assignmentError;
        const {error}=await supabase.from('schedule_entries').update({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name,weekday,starts_at,ends_at,room_id:room?.id||null}).eq('id',row.id);if(error)throw error;
      }));
      document.querySelectorAll('[data-edit-academic]').forEach(button=>button.onclick=()=>run(async()=>{
        const [type,id]=button.dataset.editAcademic.split(':');
        if(type==='year'){const row=years.data.find(x=>x.id===id);const name=prompt('Nama tahun ajaran:',row.name)?.trim();if(!name)return;const {error}=await supabase.from('academic_years').update({name}).eq('id',id);if(error)throw error;}
        if(type==='term'){const row=terms.data.find(x=>x.id===id);const starts_on=prompt('Tanggal mulai (YYYY-MM-DD):',row.starts_on||'')||null;const ends_on=prompt('Tanggal selesai (YYYY-MM-DD):',row.ends_on||'')||null;if(!validDate(starts_on)||!validDate(ends_on))throw new Error('Tanggal harus menggunakan format YYYY-MM-DD.');if(starts_on&&ends_on&&starts_on>ends_on)throw new Error('Tanggal selesai harus setelah tanggal mulai.');const {error}=await supabase.from('terms').update({starts_on,ends_on}).eq('id',id);if(error)throw error;}
        if(type==='class'){const row=classes.data.find(x=>x.id===id);const grade=Number(prompt('Tingkat kelas 1 sampai 6:',row.grade));if(!Number.isInteger(grade)||grade<1||grade>6)return;const section=(prompt('Nama rombel:',row.section)||'').trim().toUpperCase();if(!section)return;const {error}=await supabase.from('classrooms').update({grade,section,name:`Kelas ${grade}${section}`}).eq('id',id);if(error)throw error;}
        if(type==='room'){const row=rooms.data.find(x=>x.id===id);const name=prompt('Nama ruang:',row.name)?.trim();if(!name)return;const {error}=await supabase.from('rooms').update({name}).eq('id',id);if(error)throw error;}
      }));
      document.querySelectorAll('[data-delete-academic]').forEach(button=>button.onclick=()=>run(async()=>{
        const [type,id]=button.dataset.deleteAcademic.split(':');const tables={year:'academic_years',term:'terms',class:'classrooms',room:'rooms'};const table=tables[type];if(!table)return;
        if(!confirm('Hapus data ini? Jika masih dipakai data lain, database akan menolak penghapusan.'))return;
        const {error}=await supabase.from(table).delete().eq('id',id);if(error)throw new Error(`Data tidak dapat dihapus karena masih digunakan atau ada kendala database: ${backendError(error)}`);
      }));
    }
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
    async function ensureNoScheduleOverlap({term_id,classroom_id,room_id,weekday,starts_at,ends_at,excludeId}) {
      const {data,error}=await supabase.from('schedule_entries').select('id,starts_at,ends_at,classroom_id,room_id').eq('term_id',term_id).eq('weekday',weekday);
      if(error)throw error;
      const toMinutes=(value)=>Number(String(value).slice(0,2))*60+Number(String(value).slice(3,5));
      const overlaps=(data||[]).filter(row=>row.id!==excludeId&&toMinutes(starts_at)<toMinutes(row.ends_at)&&toMinutes(ends_at)>toMinutes(row.starts_at));
      if(overlaps.some(row=>row.classroom_id===classroom_id))throw new Error('Jadwal bertabrakan dengan jadwal lain pada rombel dan hari tersebut.');
      if(room_id&&overlaps.some(row=>row.room_id===room_id))throw new Error('Ruang tersebut sudah dipakai pada jam yang sama.');
    }
    document.getElementById('yearAdd').onclick = () => run(async () => {
      const name = prompt('Nama tahun ajaran (contoh 2026/2027):')?.trim(); if (!name) return;
      const current = confirm('Jadikan tahun ajaran ini sebagai tahun aktif?');
      if (current) { const { error } = await supabase.from('academic_years').update({is_current:false}).eq('is_current',true); if(error) throw error; }
      const { error } = await supabase.from('academic_years').insert({name,is_current:current}); if(error) throw error;
    });
    document.getElementById('yearActivate').onclick = () => run(async () => {
      const years=window.academicData.years;if(!years.length)throw new Error('Belum ada tahun ajaran.');
      const choice=prompt(`Pilih tahun aktif (nomor):\n${years.map((x,i)=>`${i+1}. ${x.name}${x.is_current?' (aktif)':''}`).join('\n')}`);
      const year=years[Number(choice)-1];if(!year)return;
      const {error:clearError}=await supabase.from('academic_years').update({is_current:false}).eq('is_current',true);if(clearError)throw clearError;
      const {error}=await supabase.from('academic_years').update({is_current:true}).eq('id',year.id);if(error)throw error;
    });
    document.getElementById('termAdd').onclick = () => run(async () => {
      const years = window.academicData.years; if (!years.length) throw new Error('Buat tahun ajaran terlebih dahulu.');
      const yearChoice=prompt(`Pilih tahun ajaran (nomor):\n${years.map((x,i)=>`${i+1}. ${x.name}${x.is_current?' (aktif)':''}`).join('\n')}`);
      const year=years[Number(yearChoice)-1];if(!year)return;
      const period = prompt(`Semester untuk ${year.name}: ganjil atau genap`)?.trim().toLowerCase(); if (!['ganjil','genap'].includes(period)) return;
      const starts_on = prompt('Tanggal mulai (YYYY-MM-DD), kosongkan bila belum ditentukan:')?.trim() || null;
      const ends_on = prompt('Tanggal selesai (YYYY-MM-DD), kosongkan bila belum ditentukan:')?.trim() || null;
      if(!validDate(starts_on)||!validDate(ends_on))throw new Error('Tanggal harus menggunakan format YYYY-MM-DD.');
      if(starts_on&&ends_on&&starts_on>ends_on)throw new Error('Tanggal selesai harus setelah tanggal mulai.');
      const { error } = await supabase.from('terms').insert({academic_year_id:year.id,period,starts_on,ends_on}); if(error) throw error;
    });
    document.getElementById('classAdd').onclick = () => run(async () => {
      const years = window.academicData.years; if (!years.length) throw new Error('Buat tahun ajaran terlebih dahulu.');
      const yearChoice=prompt(`Pilih tahun ajaran (nomor):\n${years.map((x,i)=>`${i+1}. ${x.name}${x.is_current?' (aktif)':''}`).join('\n')}`);
      const year=years[Number(yearChoice)-1];if(!year)return;
      const grade = Number(prompt('Tingkat kelas (1 sampai 6):')); if (!Number.isInteger(grade)||grade<1||grade>6) return;
      const section = (prompt('Rombel (contoh A):')||'A').trim().toUpperCase();
      if(!/^[A-Z0-9]{1,8}$/.test(section))throw new Error('Nama rombel gunakan 1–8 huruf atau angka.');
      const { error } = await supabase.from('classrooms').insert({name:`Kelas ${grade}${section}`,grade,section,school_year_id:year.id}); if(error) throw error;
    });
    document.getElementById('roomAdd').onclick = () => run(async () => {
      const name = prompt('Nama ruang (contoh Ruang 4A):')?.trim(); if (!name) return;
      const capacity = Number(prompt('Kapasitas (kosongkan bila tidak diketahui):')||0) || null;
      if(capacity!==null&&(!Number.isInteger(capacity)||capacity<1))throw new Error('Kapasitas ruang harus bilangan bulat positif.');
      const { error } = await supabase.from('rooms').insert({name,capacity}); if(error) throw error;
    });
    document.getElementById('scheduleAdd').onclick = () => run(async () => {
      const {terms,classes,rooms,teachers}=window.academicData;
      if (!terms.length||!classes.length) throw new Error('Siapkan semester dan rombel sebelum membuat jadwal.');
      const termChoice = prompt(`Pilih semester (nomor):\n${terms.map((x,i)=>`${i+1}. ${x.academic_years?.name||''} ${x.period}`).join('\n')}`);
      const classChoice = prompt(`Pilih rombel (nomor):\n${classes.map((x,i)=>`${i+1}. Kelas ${x.grade}${x.section}`).join('\n')}`);
      const term = terms[Number(termChoice)-1]; const classroom = classes[Number(classChoice)-1];
      if (!term||!classroom) return;
      const weekday = Number(prompt('Hari: 1 Senin, 2 Selasa, 3 Rabu, 4 Kamis, 5 Jumat, 6 Sabtu:'));
      if (!Number.isInteger(weekday)||weekday<1||weekday>6) return;
      const subject_name = prompt('Nama mata pelajaran:')?.trim(); if(!subject_name) return;
      if (!teachers.length) throw new Error('Belum ada akun guru aktif. Buat akun guru terlebih dahulu.');
      const teacherChoice = prompt(`Pilih guru (nomor):\n${teachers.map((x,i)=>`${i+1}. ${x.full_name}`).join('\n')}`);
      const teacher = teachers[Number(teacherChoice)-1]; if (!teacher) return;
      const starts_at = prompt('Mulai (HH:MM):')?.trim(); const ends_at = prompt('Selesai (HH:MM):')?.trim();
      validTimeRange(starts_at,ends_at);
      const roomChoice = rooms.length ? prompt(`Pilih ruang (nomor, kosongkan bila tidak memakai ruang):\n${rooms.map((x,i)=>`${i+1}. ${x.name}`).join('\n')}`) : null;
      const room = roomChoice ? rooms[Number(roomChoice)-1] : null;
      if (roomChoice && !room) return;
      await ensureNoScheduleOverlap({term_id:term.id,classroom_id:classroom.id,room_id:room?.id,weekday,starts_at,ends_at});
      const {error:assignmentError}=await supabase.from('teacher_assignments').upsert({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name},{onConflict:'teacher_id,classroom_id,subject_name'});if(assignmentError)throw assignmentError;
      const { error } = await supabase.from('schedule_entries').insert({term_id:term.id,classroom_id:classroom.id,teacher_id:teacher.id,subject_name,weekday,starts_at,ends_at,room_id:room?.id||null}); if(error) throw error;
    });
    await refresh();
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
