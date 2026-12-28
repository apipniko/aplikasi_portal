// Fungsi murni untuk impor pengguna, dipisah agar dapat diuji tanpa browser.

export function parseCsv(text) {
  const source = String(text).replace(/^\uFEFF/, '');
  const firstLine = source.split(/\r?\n/, 1)[0] ?? '';
  const delimiter = (firstLine.match(/;/g)?.length ?? 0) > (firstLine.match(/,/g)?.length ?? 0) ? ';' : ',';
  const rows = [];
  let row = [];
  let cell = '';
  let quoted = false;
  for (let i = 0; i < source.length; i++) {
    const char = source[i];
    if (quoted) {
      if (char === '"' && source[i + 1] === '"') { cell += '"'; i++; }
      else if (char === '"') quoted = false;
      else cell += char;
    } else if (char === '"') quoted = true;
    else if (char === delimiter) { row.push(cell); cell = ''; }
    else if (char === '\n' || char === '\r') {
      if (char === '\r' && source[i + 1] === '\n') i++;
      row.push(cell); rows.push(row); row = []; cell = '';
    } else cell += char;
  }
  if (quoted) throw new Error('Tanda kutip pada CSV tidak ditutup.');
  if (cell || row.length) { row.push(cell); rows.push(row); }
  return rows.filter((items) => items.some((item) => item.trim()));
}

export function readUserImport(text, { existingIdentities = [], classNames = [] } = {}) {
  const [header, ...lines] = parseCsv(text);
  if (!header) throw new Error('Berkas CSV kosong.');
  const columns = header.map((item) => item.trim().toLowerCase());
  const required = ['nama', 'identitas', 'peran', 'penempatan'];
  const missing = required.filter((name) => !columns.includes(name));
  if (missing.length) throw new Error(`Kolom belum ada: ${missing.join(', ')}. Kolom wajib: ${required.join(', ')}.`);
  if (!lines.length) throw new Error('Belum ada baris pengguna pada CSV.');
  const seen = new Set(existingIdentities.map((item) => String(item).trim().toLowerCase()));
  const classes = new Map(classNames.map((name) => [name.toLowerCase(), name]));
  const users = [];
  const errors = [];
  lines.forEach((line, index) => {
    const value = (name) => (line[columns.indexOf(name)] ?? '').trim();
    const name = value('nama');
    const identity = value('identitas');
    const role = value('peran').toLowerCase();
    let placement = value('penempatan');
    const fail = (message) => errors.push(`Baris ${index + 2}: ${message}`);
    if (!name || name.length > 120) return fail('nama wajib diisi, maksimal 120 karakter.');
    if (!identity || identity.length > 40) return fail('identitas wajib diisi, maksimal 40 karakter.');
    if (/^\d+([.,]\d+)?e\+?\d+$/i.test(identity)) return fail(`identitas "${identity}" diubah Excel menjadi notasi ilmiah. Format kolom sebagai Teks.`);
    if (!['siswa', 'guru'].includes(role)) return fail('peran harus siswa atau guru.');
    if (seen.has(identity.toLowerCase())) return fail(`identitas ${identity} sudah terdaftar atau ganda.`);
    if (role === 'siswa' || /^wali kelas/i.test(placement)) {
      const label = placement.replace(/^wali\s+/i, '').replace(/^kelas\s*/i, '').replace(/\s+/g, '');
      const found = classes.get(`kelas ${label}`.toLowerCase());
      if (!found) return fail(`rombel "${placement}" tidak ada di tahun ajaran aktif.`);
      placement = role === 'siswa' ? found : `Wali ${found}`;
    } else if (!placement) placement = 'Guru pengampu';
    seen.add(identity.toLowerCase());
    users.push({ full_name: name, identity_number: identity, role, assignment_label: placement });
  });
  return { users, errors };
}

export function csvCell(value) {
  const text = String(value ?? '');
  // Excel menjalankan sel yang diawali karakter ini sebagai rumus.
  const safe = /^[=+\-@\t\r]/.test(text) ? `'${text}` : text;
  return `"${safe.replace(/"/g, '""')}"`;
}

export function toCsv(rows) {
  return rows.map((row) => row.map(csvCell).join(',')).join('\r\n');
}
