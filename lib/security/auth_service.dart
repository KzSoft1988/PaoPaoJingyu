import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:pointycastle/export.dart' as pc;

/// 本地隐私门禁。默认凭据 yuyu / 123456 仅用于首次初始化派生，
/// 运行时不保存任何明文密码。
class AuthService {
  final FlutterSecureStorage _storage;
  AuthService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _kUsername = 'auth.username';
  static const _kSalt = 'auth.salt';
  static const _kHash = 'auth.hash';
  static const _kRecoveryHash = 'auth.recovery_hash';
  static const _kRecoverySalt = 'auth.recovery_salt';
  static const _kMustChangePassword = 'auth.must_change';
  static const _kFailCount = 'auth.fail_count';
  static const _kLockUntil = 'auth.lock_until';
  /// v4.3 凭据迁移标记：旧安装（nana/nn6688 或已改密的凭据）一次性重置为
  /// yuyu / 123456。写标记防止之后用户改密又被重置回去。
  static const _kCredentialsV2 = 'auth.credentials_v2';

  static const defaultUsername = 'yuyu';
  static const defaultPassword = '123456';

  static const int _iterations = 120000;
  /// 恢复码是 8 位随机高熵码，无需 12 万次派生；降低以加快改密/重置。
  static const int _recoveryIterations = 2000;
  static const int _saltBytes = 16;
  static const int _keyBytes = 32;

  bool _initialized = false;

  /// 首次启动写入默认凭据；旧安装则做一次性迁移（重置为 yuyu / 123456）。
  Future<void> ensureInitialized() async {
    if (_initialized) return;
    final existing = await _storage.read(key: _kHash);
    if (existing == null) {
      await _writeDefaultCredentials();
    } else {
      // 覆盖安装不清 secure storage，老设备凭据仍在：一次性迁移到新凭据。
      final migrated = await _storage.read(key: _kCredentialsV2);
      if (migrated != 'true') {
        await _writeDefaultCredentials();
        await _storage.write(key: _kCredentialsV2, value: 'true');
      }
    }
    _initialized = true;
  }

  Future<void> _writeDefaultCredentials() async {
    final salt = _randomSalt();
    await _storage.write(key: _kUsername, value: defaultUsername);
    await _storage.write(key: _kSalt, value: base64Encode(salt));
    await _storage.write(
        key: _kHash, value: base64Encode(await _derive(defaultPassword, salt)));
    // 用户明确指定使用 123456，不再强制改密。
    await _storage.write(key: _kMustChangePassword, value: 'false');
    await _storage.write(key: _kFailCount, value: '0');
    await _storage.delete(key: _kLockUntil);
  }

  String get lockMessage => '尝试次数过多，请稍后再试';

  Future<LoginResult> login(String username, String password) async {
    await ensureInitialized();

    final until = await _lockUntil();
    if (until != null && DateTime.now().isBefore(until)) {
      return LoginResult.locked(_remainingText(until));
    }
    if (until != null) {
      await _storage.delete(key: _kLockUntil);
    }

    final storedUser = await _storage.read(key: _kUsername);
    final saltStr = await _storage.read(key: _kSalt);
    final hashStr = await _storage.read(key: _kHash);
    if (saltStr == null || hashStr == null) return LoginResult.invalid();

    final salt = base64Decode(saltStr);
    final input = await _derive(password, salt);
    final ok = username == storedUser &&
        _constantTimeEquals(base64Encode(input), hashStr);

    if (!ok) {
      final count = (int.tryParse(await _storage.read(key: _kFailCount) ?? '0') ?? 0) + 1;
      await _storage.write(key: _kFailCount, value: count.toString());
      if (count >= 10) {
        final until = DateTime.now().add(const Duration(minutes: 5));
        await _storage.write(key: _kLockUntil, value: until.millisecondsSinceEpoch.toString());
        await _storage.write(key: _kFailCount, value: '0');
        return LoginResult.locked(_remainingText(until));
      }
      if (count >= 5) {
        final until = DateTime.now().add(const Duration(seconds: 30));
        await _storage.write(key: _kLockUntil, value: until.millisecondsSinceEpoch.toString());
        return LoginResult.locked(_remainingText(until));
      }
      return LoginResult.invalid(remainingAttempts: 5 - count);
    }

    await _storage.write(key: _kFailCount, value: '0');
    await _storage.delete(key: _kLockUntil);
    final mustChange = await _storage.read(key: _kMustChangePassword) == 'true';
    return LoginResult.success(mustChangePassword: mustChange);
  }

  /// 修改密码并生成一次性恢复码，返回恢复码明文（仅存哈希）。
  ///
  /// 密码派生与恢复码派生各一次；传入 recoveryCode 时复用外部生成的码，
  /// 避免 UI 层再单独 generateRecoveryCode() 造成重复 12 万次派生。
  Future<String> changePassword(String newPassword, {String? recoveryCode}) async {
    final salt = _randomSalt();
    await _storage.write(key: _kSalt, value: base64Encode(salt));
    await _storage.write(
        key: _kHash, value: base64Encode(await _derive(newPassword, salt)));
    await _storage.write(key: _kMustChangePassword, value: 'false');
    final code = recoveryCode ?? _newRecoveryCode();
    await _storeRecoveryCode(code);
    return code;
  }

  /// 生成一次性恢复码，仅存哈希；明文只在生成时返回一次。
  Future<String> generateRecoveryCode() async {
    final code = _newRecoveryCode();
    await _storeRecoveryCode(code);
    return code;
  }

  static const _recoveryChars = '0123456789ABCDEFGHJKLMNPQRSTUVWXYZ';

  String _newRecoveryCode() {
    final random = Random.secure();
    // 用字符表实际长度取模，避免 nextInt(36) 超出 34 字符表导致 RangeError。
    return List.generate(
      8,
      (_) => _recoveryChars[random.nextInt(_recoveryChars.length)],
    ).join();
  }

  Future<void> _storeRecoveryCode(String code) async {
    final salt = _randomSalt();
    await _storage.write(key: _kRecoverySalt, value: base64Encode(salt));
    await _storage.write(
        key: _kRecoveryHash,
        value: base64Encode(await _derive(code, salt, _recoveryIterations)));
  }

  Future<bool> hasRecoveryCode() async =>
      await _storage.read(key: _kRecoveryHash) != null;

  Future<bool> verifyRecoveryCode(String code) async {
    final saltStr = await _storage.read(key: _kRecoverySalt);
    final hashStr = await _storage.read(key: _kRecoveryHash);
    if (saltStr == null || hashStr == null) return false;
    final salt = base64Decode(saltStr);
    // 兼容旧版本用 12 万次迭代生成的恢复码。
    for (final iterations in [_recoveryIterations, _iterations]) {
      final derived = base64Encode(
          await _derive(code.toUpperCase(), salt, iterations));
      if (_constantTimeEquals(derived, hashStr)) return true;
    }
    return false;
  }

  /// 用恢复码重置密码：重置后恢复码作废。
  Future<void> resetWithRecoveryCode(String code, String newPassword) async {
    if (!await verifyRecoveryCode(code)) {
      throw ArgumentError('恢复码无效');
    }
    await changePassword(newPassword);
  }

  Future<bool> mustChangePassword() async =>
      await _storage.read(key: _kMustChangePassword) == 'true';

  Future<DateTime?> _lockUntil() async {
    final value = await _storage.read(key: _kLockUntil);
    if (value == null) return null;
    final ms = int.tryParse(value);
    return ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms);
  }

  String _remainingText(DateTime until) {
    final secs = until.difference(DateTime.now()).inSeconds + 1;
    if (secs <= 0) return '请重试';
    return '请 $secs 秒后重试';
  }

  Uint8List _randomSalt() {
    final random = Random.secure();
    return Uint8List.fromList(
        List.generate(_saltBytes, (_) => random.nextInt(256)));
  }

  /// PBKDF2 在后台 isolate 计算，UI 保持流畅。
  /// 密码用 12 万次；恢复码是高熵随机码，用低迭代即可。
  Future<Uint8List> _derive(String password, List<int> salt,
          [int iterations = _iterations]) =>
      compute(
        _deriveOnIsolate,
        _DeriveArgs(password, Uint8List.fromList(salt), iterations, _keyBytes),
      );

  bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return diff == 0;
  }
}

class LoginResult {
  final bool success;
  final bool locked;
  final String? message;
  final bool mustChangePassword;
  final int? remainingAttempts;

  const LoginResult._({
    required this.success,
    required this.locked,
    this.message,
    this.mustChangePassword = false,
    this.remainingAttempts,
  });

  factory LoginResult.success({required bool mustChangePassword}) => LoginResult._(
        success: true,
        locked: false,
        mustChangePassword: mustChangePassword,
      );
  factory LoginResult.invalid({int? remainingAttempts}) => LoginResult._(
        success: false,
        locked: false,
        message: '用户名或密码不正确',
        remainingAttempts: remainingAttempts,
      );
  factory LoginResult.locked(String message) => LoginResult._(
        success: false,
        locked: true,
        message: message,
      );
}

/// 后台 isolate 的 PBKDF2 参数（compute 要求单一可序列化入参）。
class _DeriveArgs {
  final String password;
  final Uint8List salt;
  final int iterations;
  final int keyBytes;

  const _DeriveArgs(this.password, this.salt, this.iterations, this.keyBytes);
}

/// 在后台 isolate 执行 PBKDF2-SHA256 派生。
Uint8List _deriveOnIsolate(_DeriveArgs args) {
  final derivator = pc.PBKDF2KeyDerivator(pc.HMac(pc.SHA256Digest(), 64));
  derivator.init(pc.Pbkdf2Parameters(
    args.salt,
    args.iterations,
    args.keyBytes,
  ));
  return derivator.process(Uint8List.fromList(utf8.encode(args.password)));
}
