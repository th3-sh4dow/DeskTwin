import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'package:ffi/ffi.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Zero-dependency OS-backed secret storage.
///
/// - On Windows: encrypts bytes with Windows DPAPI (`crypt32.dll`
///   `CryptProtectData` / `CryptUnprotectData`) directly via `dart:ffi`.
///   No C++ ATL dependency required; bound strictly to the current Windows user.
/// - On Android: stores in the app-private sandbox directory
///   (`getApplicationSupportDirectory()`), inaccessible to other apps.
class SecureKeyStore {
  Future<String?> read(String key) async {
    final file = await _fileFor(key);
    if (!await file.exists()) return null;
    final raw = await file.readAsBytes();
    if (raw.isEmpty) return null;

    if (Platform.isWindows) {
      final decrypted = _WindowsDpapi.unprotect(raw);
      if (decrypted != null) {
        return utf8.decode(decrypted);
      }
      // Graceful fallback if blob was stored plaintext before DPAPI upgrade.
      try {
        return utf8.decode(raw);
      } catch (_) {
        return null;
      }
    }
    return utf8.decode(raw);
  }

  Future<void> write(String key, String value) async {
    final file = await _fileFor(key);
    await file.parent.create(recursive: true);
    final plainBytes = Uint8List.fromList(utf8.encode(value));

    if (Platform.isWindows) {
      final protected = _WindowsDpapi.protect(plainBytes);
      if (protected != null) {
        await file.writeAsBytes(protected, flush: true);
        return;
      }
    }
    await file.writeAsBytes(plainBytes, flush: true);
  }

  Future<File> _fileFor(String key) async {
    final dir = await getApplicationSupportDirectory();
    return File(p.join(dir.path, 'identity', '$key.bin'));
  }
}

final class _DataBlob extends Struct {
  @Uint32()
  external int cbData;
  external Pointer<Uint8> pbData;
}

typedef _CryptProtectDataNative = Int32 Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Utf16> szDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  Uint32 dwFlags,
  Pointer<_DataBlob> pDataOut,
);
typedef _CryptProtectDataDart = int Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Utf16> szDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  int dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _CryptUnprotectDataNative = Int32 Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Pointer<Utf16>> ppszDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  Uint32 dwFlags,
  Pointer<_DataBlob> pDataOut,
);
typedef _CryptUnprotectDataDart = int Function(
  Pointer<_DataBlob> pDataIn,
  Pointer<Pointer<Utf16>> ppszDataDescr,
  Pointer<_DataBlob> pOptionalEntropy,
  Pointer<Void> pvReserved,
  Pointer<Void> pPromptStruct,
  int dwFlags,
  Pointer<_DataBlob> pDataOut,
);

typedef _LocalFreeNative = Pointer<Void> Function(Pointer<Void> hMem);
typedef _LocalFreeDart = Pointer<Void> Function(Pointer<Void> hMem);

/// Minimal Windows DPAPI wrapper via `crypt32.dll` + `kernel32.dll`.
class _WindowsDpapi {
  static const int _cryptprotectUiForbidden = 0x1;

  static Uint8List? protect(Uint8List plain) {
    if (!Platform.isWindows) return null;
    try {
      final crypt32 = DynamicLibrary.open('crypt32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final protectFn = crypt32
          .lookupFunction<_CryptProtectDataNative, _CryptProtectDataDart>(
        'CryptProtectData',
      );
      final localFree =
          kernel32.lookupFunction<_LocalFreeNative, _LocalFreeDart>('LocalFree');

      final inData = calloc<Uint8>(plain.length);
      inData.asTypedList(plain.length).setAll(0, plain);

      final inBlob = calloc<_DataBlob>();
      inBlob.ref.cbData = plain.length;
      inBlob.ref.pbData = inData;

      final outBlob = calloc<_DataBlob>();
      try {
        final ok = protectFn(
          inBlob,
          nullptr,
          nullptr,
          nullptr,
          nullptr,
          _cryptprotectUiForbidden,
          outBlob,
        );
        if (ok == 0 || outBlob.ref.pbData == nullptr) return null;
        final result = Uint8List.fromList(
          outBlob.ref.pbData.asTypedList(outBlob.ref.cbData),
        );
        localFree(outBlob.ref.pbData.cast<Void>());
        return result;
      } finally {
        calloc.free(inData);
        calloc.free(inBlob);
        calloc.free(outBlob);
      }
    } catch (_) {
      return null;
    }
  }

  static Uint8List? unprotect(Uint8List encrypted) {
    if (!Platform.isWindows) return null;
    try {
      final crypt32 = DynamicLibrary.open('crypt32.dll');
      final kernel32 = DynamicLibrary.open('kernel32.dll');
      final unprotectFn = crypt32
          .lookupFunction<_CryptUnprotectDataNative, _CryptUnprotectDataDart>(
        'CryptUnprotectData',
      );
      final localFree =
          kernel32.lookupFunction<_LocalFreeNative, _LocalFreeDart>('LocalFree');

      final inData = calloc<Uint8>(encrypted.length);
      inData.asTypedList(encrypted.length).setAll(0, encrypted);

      final inBlob = calloc<_DataBlob>();
      inBlob.ref.cbData = encrypted.length;
      inBlob.ref.pbData = inData;

      final outBlob = calloc<_DataBlob>();
      try {
        final ok = unprotectFn(
          inBlob,
          nullptr,
          nullptr,
          nullptr,
          nullptr,
          _cryptprotectUiForbidden,
          outBlob,
        );
        if (ok == 0 || outBlob.ref.pbData == nullptr) return null;
        final result = Uint8List.fromList(
          outBlob.ref.pbData.asTypedList(outBlob.ref.cbData),
        );
        localFree(outBlob.ref.pbData.cast<Void>());
        return result;
      } finally {
        calloc.free(inData);
        calloc.free(inBlob);
        calloc.free(outBlob);
      }
    } catch (_) {
      return null;
    }
  }
}
