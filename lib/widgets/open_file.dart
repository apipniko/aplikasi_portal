import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../data/error_text.dart';

/// Membuka tautan sementara berkas di aplikasi atau peramban perangkat.
Future<void> openSignedFile(
  BuildContext context,
  Future<String> Function() signedUrl,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final opened = await launchUrl(
      Uri.parse(await signedUrl()),
      mode: LaunchMode.externalApplication,
    );
    if (opened) return;
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Tidak ada aplikasi untuk membuka berkas ini.'),
      ),
    );
  } catch (error) {
    messenger.showSnackBar(
      SnackBar(content: Text('Berkas gagal dibuka: ${errorText(error)}')),
    );
  }
}
