import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'sesi.dart';

/// Implementasi default (Android/iOS/Desktop) memakai FlutterSecureStorage.
PenyimpanAman buatPenyimpanAmanBawaan() => _PenyimpanNative();

class _PenyimpanNative implements PenyimpanAman {
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  @override
  Future<String?> read({required String key}) => _storage.read(key: key);

  @override
  Future<void> write({required String key, required String value}) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete({required String key}) => _storage.delete(key: key);
}
