import 'dart:convert';
import 'dart:typed_data';

/// Satu baris jadwal pada berkas PDF.
class SchedulePdfRow {
  const SchedulePdfRow({
    required this.day,
    required this.time,
    required this.subject,
    this.detail = '',
    this.room = '',
  });

  /// Nama guru pada jadwal siswa, atau rombel pada jadwal guru.
  final String detail;
  final String day, time, subject, room;

  bool get isBreak => subject.trim().toLowerCase() == 'istirahat';
}

const _pageWidth = 595.0, _pageHeight = 842.0, _margin = 40.0;
const _padding = 6.0, _lineHeight = 11.5;
const _green = '0.051 0.431 0.247', _ink = '0.067 0.110 0.176';
const _muted = '0.35 0.39 0.37', _rule = '0.80 0.84 0.81';
const _columnWidths = [85.0, 175.0, 165.0, 90.0];

/// Lebar huruf Helvetica untuk kode 32-126, per 1000 satuan.
const _widths = [
  278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, //
  278, 556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584,
  584, 556, 1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556,
  833, 722, 778, 667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278,
  278, 278, 469, 556, 333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222,
  500, 222, 833, 556, 556, 556, 556, 333, 500, 278, 556, 500, 722, 500, 500,
  500, 334, 260, 334, 584,
];

/// Menyusun jadwal satu rombel menjadi PDF A4. Baris sudah harus terurut.
Uint8List buildSchedulePdf({
  required String title,
  required List<String> details,
  required List<SchedulePdfRow> rows,
  String detailLabel = 'Guru',
}) {
  final labels = ['Jam', 'Mata Pelajaran', detailLabel, 'Ruang'];
  final pages = <StringBuffer>[];
  late StringBuffer page;
  var y = 0.0;

  void text(
    String value,
    double x,
    double baseline, {
    double size = 9.5,
    bool bold = false,
    String color = _ink,
  }) => page.writeln(
    'BT /${bold ? 'F2' : 'F1'} $size Tf $color rg '
    '${_n(x)} ${_n(baseline)} Td (${_escape(value)}) Tj ET',
  );

  void fill(
    double x,
    double top,
    double width,
    double height,
    String color,
  ) => page.writeln(
    '$color rg ${_n(x)} ${_n(top - height)} ${_n(width)} ${_n(height)} re f',
  );

  void newPage() {
    page = StringBuffer();
    pages.add(page);
    y = _pageHeight - _margin;
  }

  void dayHeader(String day, {bool continued = false}) {
    const width = _pageWidth - _margin * 2;
    fill(_margin, y, width, 17, _green);
    text(
      continued ? '$day (lanjutan)' : day,
      _margin + _padding,
      y - 12.5,
      size: 11,
      bold: true,
      color: '1 1 1',
    );
    y -= 17;
    fill(_margin, y, width, 13, '0.91 0.96 0.93');
    var x = _margin;
    for (var i = 0; i < labels.length; i++) {
      text(labels[i], x + _padding, y - 9.5, size: 8.5, bold: true);
      x += _columnWidths[i];
    }
    y -= 13;
  }

  newPage();
  text(
    'SD Muhammadiyah Tamantirto',
    _margin,
    y - 10,
    bold: true,
    color: _green,
  );
  y -= 32;
  for (final line in _wrap(title, _pageWidth - _margin * 2, 18)) {
    text(line, _margin, y, size: 18, bold: true);
    y -= 22;
  }
  for (final detail in details) {
    for (final line in _wrap(detail, _pageWidth - _margin * 2, 10)) {
      text(line, _margin, y, size: 10, color: _muted);
      y -= 14;
    }
  }
  y -= 4;

  String? day;
  for (final row in rows) {
    final cells = [
      row.time,
      row.subject,
      row.isBreak || row.detail.trim().isEmpty ? '-' : row.detail,
      row.isBreak || row.room.trim().isEmpty ? '-' : row.room,
    ];
    final lines = [
      for (var i = 0; i < cells.length; i++)
        _wrap(cells[i], _columnWidths[i] - _padding * 2, 9.5),
    ];
    final count = lines
        .map((item) => item.length)
        .reduce((a, b) => a > b ? a : b);
    final height = count * _lineHeight + 4;
    final newDay = row.day != day;
    // Judul hari tidak boleh tertinggal sendirian di dasar halaman.
    final needed = height + (newDay ? 38 : 0);
    if (y - needed < _margin + 14) {
      newPage();
      dayHeader(row.day, continued: !newDay);
    } else if (newDay) {
      y -= 8;
      dayHeader(row.day);
    }
    day = row.day;

    if (row.isBreak) {
      fill(_margin, y, _pageWidth - _margin * 2, height, '1 0.97 0.88');
    }
    var x = _margin;
    for (var i = 0; i < lines.length; i++) {
      for (var j = 0; j < lines[i].length; j++) {
        text(
          lines[i][j],
          x + _padding,
          y - 10.5 - j * _lineHeight,
          bold: i == 1,
        );
      }
      x += _columnWidths[i];
    }
    y -= height;
    page.writeln(
      '$_rule RG 0.5 w ${_n(_margin)} ${_n(y)} m '
      '${_n(_pageWidth - _margin)} ${_n(y)} l S',
    );
  }

  for (var i = 0; i < pages.length; i++) {
    page = pages[i];
    text(
      'Halaman ${i + 1} dari ${pages.length}',
      _margin,
      _margin - 14,
      size: 8,
      color: _muted,
    );
  }
  return _document(title, [for (final item in pages) item.toString()]);
}

/// Nama berkas yang aman dipakai di Android, Windows, dan peramban.
String schedulePdfFileName(String owner) {
  final safe = owner
      .replaceAll(RegExp(r'[^A-Za-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return safe.isEmpty ? 'Jadwal-Pelajaran.pdf' : 'Jadwal-$safe.pdf';
}

Uint8List _document(String title, List<String> pages) {
  final objects = <String>[
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count ${pages.length} /Kids '
        '[${[for (var i = 0; i < pages.length; i++) '${6 + i * 2} 0 R'].join(' ')}] >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>',
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>',
    '<< /Title (${_escape(title)}) >>',
    for (var i = 0; i < pages.length; i++) ...[
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 ${_n(_pageWidth)} ${_n(_pageHeight)}] '
          '/Resources << /Font << /F1 3 0 R /F2 4 0 R >> >> /Contents ${7 + i * 2} 0 R >>',
      '<< /Length ${pages[i].length} >>\nstream\n${pages[i]}\nendstream',
    ],
  ];
  // Seluruh isi sudah Latin-1, jadi panjang teks sama dengan jumlah byte.
  final output = StringBuffer('%PDF-1.4\n%\u00e2\u00e3\u00cf\u00d3\n');
  final offsets = <int>[];
  for (var i = 0; i < objects.length; i++) {
    offsets.add(output.length);
    output.write('${i + 1} 0 obj\n${objects[i]}\nendobj\n');
  }
  final xref = output.length;
  output.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    output.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  output.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R /Info 5 0 R >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  return latin1.encode(output.toString());
}

String _n(double value) => value.toStringAsFixed(2);

/// Huruf di luar Latin-1 diganti padanan terdekat atau tanda tanya.
String _latin(String value) {
  final result = StringBuffer();
  for (final rune in value.runes) {
    result.write(switch (rune) {
      0x2018 || 0x2019 || 0x02BC || 0x02BB => "'",
      0x201C || 0x201D => '"',
      0x2010 || 0x2011 || 0x2013 || 0x2014 => '-',
      0x2022 => '\u00b7',
      < 0x20 || 0xA0 => ' ',
      >= 0x7F && < 0xA0 => ' ',
      <= 0xFF => String.fromCharCode(rune),
      _ => '?',
    });
  }
  return result.toString();
}

String _escape(String value) =>
    _latin(value)
        .replaceAll(r'\', r'\\')
        .replaceAll('(', r'\(')
        .replaceAll(')', r'\)');

double _textWidth(String value, double size) {
  var total = 0;
  for (final code in value.codeUnits) {
    total += code >= 32 && code <= 126 ? _widths[code - 32] : 667;
  }
  // Cadangan karena huruf tebal sedikit lebih lebar.
  return total * size * 1.08 / 1000;
}

List<String> _wrap(String value, double maxWidth, double size) {
  final lines = <String>[];
  var current = '';
  for (var word in _latin(value).trim().split(RegExp(r'\s+'))) {
    final joined = current.isEmpty ? word : '$current $word';
    if (_textWidth(joined, size) <= maxWidth) {
      current = joined;
      continue;
    }
    if (current.isNotEmpty) lines.add(current);
    while (_textWidth(word, size) > maxWidth) {
      var end = word.length - 1;
      while (end > 1 && _textWidth(word.substring(0, end), size) > maxWidth) {
        end--;
      }
      lines.add(word.substring(0, end));
      word = word.substring(end);
    }
    current = word;
  }
  lines.add(current);
  return lines;
}
