import 'package:drift/drift.dart';

/// Stub executor Web (Mode Lokal penuh berjalan optimal di Android/Desktop SQLite;
/// pada Web diarahkan ke Mode Server atau in-memory saat uji).
QueryExecutor buatExecutorBerkas() =>
    throw UnsupportedError('SQLite lokal berkas hanya didukung di Android/Desktop.');

QueryExecutor buatExecutorMemori() =>
    throw UnsupportedError('SQLite memori hanya didukung di native.');
