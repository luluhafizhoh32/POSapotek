import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

/// Implementasi murni Dart SHA-256 + HMAC-SHA256 + PBKDF2-HMAC-SHA256
/// untuk hashing kata sandi di Mode Lokal tanpa dependensi tambahan.
abstract final class SandiLokal {
  static const int _iterasi = 10000;
  static const int _panjangKunci = 32;

  static String hashKataSandi(String kataSandi, {Uint8List? saltKustom}) {
    final salt = saltKustom ?? _buatSaltAcak(16);
    final dk = _pbkdf2HmacSha256(
      Uint8List.fromList(utf8.encode(kataSandi)),
      salt,
      _iterasi,
      _panjangKunci,
    );
    return 'pbkdf2_sha256\$$_iterasi\$${_keHex(salt)}\$${_keHex(dk)}';
  }

  static bool verifikasiKataSandi(String kataSandi, String hashTersimpan) {
    final bagian = hashTersimpan.split('\$');
    if (bagian.length != 4 || bagian[0] != 'pbkdf2_sha256') return false;
    final iterasi = int.tryParse(bagian[1]);
    if (iterasi == null || iterasi < 1000) return false;
    final salt = _dariHex(bagian[2]);
    final target = _dariHex(bagian[3]);
    if (salt == null || target == null) return false;

    final hasil = _pbkdf2HmacSha256(
      Uint8List.fromList(utf8.encode(kataSandi)),
      salt,
      iterasi,
      target.length,
    );
    return _samaKonstan(hasil, target);
  }

  /// Hash SHA-256 hex (berguna juga untuk checksum file cadangan .pharmapos).
  static String sha256Hex(List<int> bytes) => _keHex(_sha256(bytes));

  static Uint8List _buatSaltAcak(int panjang) {
    final rng = Random.secure();
    return Uint8List.fromList(
      List<int>.generate(panjang, (_) => rng.nextInt(256)),
    );
  }

  static bool _samaKonstan(Uint8List a, Uint8List b) {
    if (a.length != b.length) return false;
    int diff = 0;
    for (int i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String _keHex(Uint8List bytes) {
    final sb = StringBuffer();
    for (final b in bytes) {
      sb.write(b.toRadixString(16).padLeft(2, '0'));
    }
    return sb.toString();
  }

  static Uint8List? _dariHex(String hex) {
    if (hex.length % 2 != 0) return null;
    final out = Uint8List(hex.length ~/ 2);
    for (int i = 0; i < out.length; i++) {
      final v = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
      if (v == null) return null;
      out[i] = v;
    }
    return out;
  }

  static Uint8List _pbkdf2HmacSha256(
    Uint8List password,
    Uint8List salt,
    int iterations,
    int dkLen,
  ) {
    const hLen = 32;
    final numBlocks = (dkLen + hLen - 1) ~/ hLen;
    final out = Uint8List(numBlocks * hLen);

    for (int block = 1; block <= numBlocks; block++) {
      final saltBlock = Uint8List(salt.length + 4);
      saltBlock.setRange(0, salt.length, salt);
      saltBlock[salt.length] = (block >> 24) & 0xff;
      saltBlock[salt.length + 1] = (block >> 16) & 0xff;
      saltBlock[salt.length + 2] = (block >> 8) & 0xff;
      saltBlock[salt.length + 3] = block & 0xff;

      var u = _hmacSha256(password, saltBlock);
      final t = Uint8List.fromList(u);
      for (int i = 1; i < iterations; i++) {
        u = _hmacSha256(password, u);
        for (int j = 0; j < hLen; j++) {
          t[j] ^= u[j];
        }
      }
      out.setRange((block - 1) * hLen, block * hLen, t);
    }
    return Uint8List.sublistView(out, 0, dkLen);
  }

  static Uint8List _hmacSha256(Uint8List key, Uint8List data) {
    const blockSize = 64;
    var k = key.length > blockSize ? _sha256(key) : key;
    final paddedKey = Uint8List(blockSize)..setRange(0, k.length, k);

    final oKeyPad = Uint8List(blockSize);
    final iKeyPad = Uint8List(blockSize);
    for (int i = 0; i < blockSize; i++) {
      oKeyPad[i] = paddedKey[i] ^ 0x5c;
      iKeyPad[i] = paddedKey[i] ^ 0x36;
    }

    final inner = Uint8List(blockSize + data.length)
      ..setRange(0, blockSize, iKeyPad)
      ..setRange(blockSize, blockSize + data.length, data);
    final innerHash = _sha256(inner);

    final outer = Uint8List(blockSize + innerHash.length)
      ..setRange(0, blockSize, oKeyPad)
      ..setRange(blockSize, blockSize + innerHash.length, innerHash);
    return _sha256(outer);
  }

  static const List<int> _k = [
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1,
    0x923f82a4, 0xab1c5ed5, 0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174, 0xe49b69c1, 0xefbe4786,
    0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147,
    0x06ca6351, 0x14292967, 0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85, 0xa2bfe8a1, 0xa81a664b,
    0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a,
    0x5b9cca4f, 0x682e6ff3, 0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];

  static int _rotr(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);

  static Uint8List _sha256(List<int> input) {
    final bitLen = input.length * 8;
    final padLen = ((56 - (input.length + 1) % 64) + 64) % 64;
    final msg = Uint8List(input.length + 1 + padLen + 8);
    msg.setRange(0, input.length, input);
    msg[input.length] = 0x80;
    final bd = ByteData.view(msg.buffer);
    bd.setUint64(msg.length - 8, bitLen, Endian.big);

    int h0 = 0x6a09e667;
    int h1 = 0xbb67ae85;
    int h2 = 0x3c6ef372;
    int h3 = 0xa54ff53a;
    int h4 = 0x510e527f;
    int h5 = 0x9b05688c;
    int h6 = 0x1f83d9ab;
    int h7 = 0x5be0cd19;

    final w = List<int>.filled(64, 0);

    for (int offset = 0; offset < msg.length; offset += 64) {
      for (int i = 0; i < 16; i++) {
        w[i] = bd.getUint32(offset + i * 4, Endian.big);
      }
      for (int i = 16; i < 64; i++) {
        final s0 = _rotr(w[i - 15], 7) ^ _rotr(w[i - 15], 18) ^ (w[i - 15] >>> 3);
        final s1 = _rotr(w[i - 2], 17) ^ _rotr(w[i - 2], 19) ^ (w[i - 2] >>> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }

      int a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;

      for (int i = 0; i < 64; i++) {
        final s1 = _rotr(e, 6) ^ _rotr(e, 11) ^ _rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final temp1 = (h + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = _rotr(a, 2) ^ _rotr(a, 13) ^ _rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final temp2 = (s0 + maj) & 0xffffffff;

        h = g;
        g = f;
        f = e;
        e = (d + temp1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (temp1 + temp2) & 0xffffffff;
      }

      h0 = (h0 + a) & 0xffffffff;
      h1 = (h1 + b) & 0xffffffff;
      h2 = (h2 + c) & 0xffffffff;
      h3 = (h3 + d) & 0xffffffff;
      h4 = (h4 + e) & 0xffffffff;
      h5 = (h5 + f) & 0xffffffff;
      h6 = (h6 + g) & 0xffffffff;
      h7 = (h7 + h) & 0xffffffff;
    }

    final digest = Uint8List(32);
    final outBd = ByteData.view(digest.buffer);
    outBd.setUint32(0, h0, Endian.big);
    outBd.setUint32(4, h1, Endian.big);
    outBd.setUint32(8, h2, Endian.big);
    outBd.setUint32(12, h3, Endian.big);
    outBd.setUint32(16, h4, Endian.big);
    outBd.setUint32(20, h5, Endian.big);
    outBd.setUint32(24, h6, Endian.big);
    outBd.setUint32(28, h7, Endian.big);
    return digest;
  }
}
