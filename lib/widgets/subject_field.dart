import 'package:flutter/material.dart';

/// Daftar mapel rombel. Bila belum ada jadwal, wali kelas mengetik sendiri.
class SubjectField extends StatefulWidget {
  const SubjectField({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.decoration = const InputDecoration(),
  });
  final List<String> options;
  final String value;
  final ValueChanged<String> onChanged;
  final InputDecoration decoration;

  @override
  State<SubjectField> createState() => _SubjectFieldState();
}

class _SubjectFieldState extends State<SubjectField> {
  late final _controller = TextEditingController(text: widget.value);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.options.isEmpty) {
      return TextField(
        controller: _controller,
        decoration: widget.decoration.copyWith(
          hintText: 'Tulis nama mata pelajaran',
        ),
        onChanged: widget.onChanged,
      );
    }
    final options = {
      if (widget.value.isNotEmpty) widget.value,
      ...widget.options,
    }.toList();
    return DropdownButtonFormField<String>(
      key: ValueKey(options.join('|')),
      initialValue: widget.value.isEmpty ? null : widget.value,
      isExpanded: true,
      decoration: widget.decoration,
      hint: const Text('Pilih mata pelajaran'),
      items: [
        for (final option in options)
          DropdownMenuItem(value: option, child: Text(option)),
      ],
      onChanged: (value) {
        if (value != null) widget.onChanged(value);
      },
    );
  }
}
