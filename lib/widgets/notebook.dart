import 'package:flutter/material.dart';

/// Bahasa visual portal: lembar buku tulis. Waktu atau tanggal selalu di kiri
/// garis tepi, isinya di kanan.
abstract final class Notebook {
  static const desk = Color(0xFFEDF2F6);
  static const paper = Color(0xFFFFFFFF);
  static const rule = Color(0xFFC9D8E5);
  static const margin = Color(0xFFE0696B);
  static const ink = Color(0xFF17264A);
  static const pencil = Color(0xFF56627A);
  static const green = Color(0xFF0B6B3A);
  static const marker = Color(0xFFFFE96B);
}

/// Judul halaman di atas isi, menggantikan bilah aplikasi.
class PageTitle extends StatelessWidget {
  const PageTitle(this.title, {super.key, this.note});
  final String title;
  final String? note;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: Notebook.paper,
    padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            style: const TextStyle(
              color: Notebook.ink,
              fontSize: 24,
              height: 1.25,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (note != null)
          Text(
            note!,
            style: const TextStyle(color: Notebook.pencil, fontSize: 15),
          ),
      ],
    ),
  );
}

/// Bagian selebar layar: judul, lalu baris bergaris dengan garis tepi merah.
class NotebookSection extends StatelessWidget {
  const NotebookSection({
    super.key,
    required this.title,
    required this.rows,
    this.empty,
    this.action,
  });

  final String title;
  final List<Widget> rows;

  /// Kalimat yang tampil saat [rows] kosong.
  final String? empty;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Container(
    color: Notebook.paper,
    margin: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    style: const TextStyle(
                      color: Notebook.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              ?action,
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: Notebook.rule),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Text(
              empty ?? '',
              style: const TextStyle(color: Notebook.pencil, fontSize: 15),
            ),
          )
        else
          NotebookSheet(rows: rows),
      ],
    ),
  );
}

/// Baris bergaris dengan garis tepi merah, tanpa judul.
class NotebookSheet extends StatelessWidget {
  const NotebookSheet({super.key, required this.rows});
  final List<Widget> rows;

  static double marginOffset(BuildContext context) =>
      16 + MediaQuery.textScalerOf(context).scale(62);

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Notebook.paper,
    child: Stack(
      children: [
        Column(children: rows),
        Positioned(
          left: marginOffset(context),
          top: 0,
          bottom: 0,
          width: 1.5,
          child: const ColoredBox(color: Notebook.margin),
        ),
      ],
    ),
  );
}

class NotebookRow extends StatelessWidget {
  const NotebookRow({
    super.key,
    required this.lead,
    required this.title,
    this.leadNote,
    this.note,
    this.quiet = false,
    this.marked = false,
    this.onTap,
  });

  /// Jam, tanggal, atau jumlah di kiri garis tepi.
  final String lead;
  final String title;
  final String? leadNote, note;

  /// Baris yang tidak perlu menonjol, misalnya istirahat.
  final bool quiet;

  /// Distabilo: sesi yang sedang berlangsung.
  final bool marked;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    type: MaterialType.transparency,
    child: InkWell(
      onTap: onTap,
      child: Container(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: Notebook.rule)),
        ),
        padding: const EdgeInsets.symmetric(vertical: 9),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: NotebookSheet.marginOffset(context),
              child: Padding(
                padding: const EdgeInsets.only(left: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      lead,
                      style: TextStyle(
                        color: quiet ? Notebook.pencil : Notebook.ink,
                        fontSize: 16,
                        fontWeight: quiet ? FontWeight.w400 : FontWeight.w700,
                      ),
                    ),
                    if (leadNote != null)
                      Text(
                        leadNote!,
                        style: const TextStyle(
                          color: Notebook.pencil,
                          fontSize: 14,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      color: quiet ? Notebook.pencil : Notebook.ink,
                      backgroundColor: marked ? Notebook.marker : null,
                      fontSize: 16,
                      fontWeight: quiet ? FontWeight.w400 : FontWeight.w700,
                    ),
                  ),
                  if (note != null && note!.isNotEmpty)
                    Text(
                      note!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Notebook.pencil,
                        fontSize: 14,
                      ),
                    ),
                ],
              ),
            ),
            if (onTap != null)
              const Padding(
                padding: EdgeInsets.only(left: 6, right: 10, top: 2),
                child: Icon(Icons.chevron_right, color: Notebook.pencil),
              )
            else
              const SizedBox(width: 16),
          ],
        ),
      ),
    ),
  );
}
