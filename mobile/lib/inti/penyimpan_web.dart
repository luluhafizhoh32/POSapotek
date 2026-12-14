import 'dart:js_interop';
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'sesi.dart';

@JS('window.localStorage')
external _JsStorage? get _localStorage;

@JS()
extension type _JsStorage(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// Implementasi Web: mencoba FlutterSecureStorage (WebCrypto) terlebih dahulu,
/// lalu otomatis jatuh ke window.localStorage jika berjalan di HTTP non-localhost
/// di mana WebCrypto diblokir browser.
PenyimpanAman buatPenyimpanAmanBawaan() => _PenyimpanWeb();

class _PenyimpanWeb implements PenyimpanAman {
  static const _prefix = 'pharmapos_sesi_';
  final FlutterSecureStorage _secure = const FlutterSecureStorage();

  @override
  Future<String?> read({required String key}) async {
    try {
      final v = await _secure.read(key: key);
      if (v != null) return v;
    } catch (_) {
      // WebCrypto tidak tersedia pada konteks HTTP non-localhost
    }
    try {
      return _localStorage?.getItem('$_prefix$key');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> write({required String key, required String value}) async {
    try {
      await _secure.write(key: key, value: value);
    } catch (_) {
      // Abaikan jika WebCrypto tidak tersedia
    }
    try {
      _localStorage?.setItem('$_prefix$key', value);
    } catch (e) {
      // Fallback jika localStorage diblokir mode privasi browser
      debugPrint('Gagal menulis localStorage web ($key): $e');
    }
  }

  @override
  Future<void> delete({required String key}) async {
    try {
      await _secure.delete(key: key);
    } catch (e) {
      // Fallback hapus dari secure storage web
      debugPrint('Gagal menghapus secure storage web ($key): $e');
    }
    try {
      _localStorage?.removeItem('$_prefix$key');
    } catch (e) {
      // Fallback hapus dari localStorage web
      debugPrint('Gagal menghapus localStorage web ($key): $e');
    }
  }
}
