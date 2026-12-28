import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import 'portal_repository.dart';

String errorText(Object? error) => switch (error) {
  ParallelWaitError(:final errors) => errorText(_firstError(errors)),
  PortalException(:final message) => message,
  PostgrestException(code: '42501') =>
    'Akun ini tidak memiliki izin untuk tindakan tersebut.',
  PostgrestException(code: 'PGRST202') =>
    'Server belum diperbarui. Hubungi administrator.',
  PostgrestException(:final message) => message,
  AuthRetryableFetchException() => 'Periksa koneksi internet, lalu coba lagi.',
  AuthException(:final message) => message,
  StorageException(:final message) => message,
  ArgumentError(:final message?) => '$message',
  _ => 'Periksa koneksi internet, lalu coba lagi.',
};

Object? _firstError(Object? errors) {
  final values = switch (errors) {
    (final a, final b) => [a, b],
    (final a, final b, final c, final d, final e) => [a, b, c, d, e],
    (final a, final b, final c, final d, final e, final f) => [
      a,
      b,
      c,
      d,
      e,
      f,
    ],
    _ => const <Object?>[],
  };
  final first = values.whereType<AsyncError>().firstOrNull;
  return first?.error;
}
