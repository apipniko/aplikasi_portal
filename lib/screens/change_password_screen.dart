import 'package:flutter/material.dart';

import '../data/error_text.dart';
import '../data/portal_repository.dart';

class ChangePasswordScreen extends StatefulWidget {
  const ChangePasswordScreen({super.key, required this.isTeacher});
  final bool isTeacher;

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _repeat = TextEditingController();
  bool _hidden = true;
  bool _saving = false;

  int get _minimum => widget.isTeacher ? 8 : 6;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _repeat.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      await PortalRepository().changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
      if (!mounted) return;
      messenger.showSnackBar(
        const SnackBar(content: Text('Sandi berhasil diganti.')),
      );
      navigator.pop();
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(errorText(error))));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label,
    String? Function(String) validate,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: TextFormField(
      controller: controller,
      obscureText: _hidden,
      maxLength: 20,
      decoration: InputDecoration(labelText: label, counterText: ''),
      validator: (value) => validate(value ?? ''),
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Ganti PIN / Kata Sandi')),
    body: Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _field(
            _current,
            'Sandi saat ini',
            (value) => value.isEmpty ? 'Sandi saat ini wajib diisi' : null,
          ),
          _field(
            _next,
            'Sandi baru',
            (value) => value.length < _minimum
                ? 'Sandi baru minimal $_minimum karakter'
                : value == _current.text
                ? 'Sandi baru harus berbeda dari sandi saat ini'
                : null,
          ),
          _field(
            _repeat,
            'Ulangi sandi baru',
            (value) => value != _next.text ? 'Sandi baru tidak sama' : null,
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tampilkan sandi'),
            value: !_hidden,
            onChanged: (value) => setState(() => _hidden = !value),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: _saving ? null : _save,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
            ),
            child: Text(_saving ? 'Menyimpan...' : 'Simpan sandi baru'),
          ),
        ],
      ),
    ),
  );
}
