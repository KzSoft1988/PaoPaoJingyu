import 'package:flutter_test/flutter_test.dart';
import 'package:bubble_whale/security/auth_service.dart';

void main() {
  group('AuthService 登录逻辑', () {
    // 由于 flutter_secure_storage 依赖平台通道，这里仅验证结果类型契约。
    test('LoginResult 工厂构造', () {
      final ok = LoginResult.success(mustChangePassword: true);
      expect(ok.success, true);
      expect(ok.mustChangePassword, true);

      final invalid = LoginResult.invalid(remainingAttempts: 3);
      expect(invalid.success, false);
      expect(invalid.remainingAttempts, 3);

      final locked = LoginResult.locked('请 30 秒后重试');
      expect(locked.locked, true);
      expect(locked.message, '请 30 秒后重试');
    });

    test('默认凭据常量', () {
      expect(AuthService.defaultUsername, 'nana');
      expect(AuthService.defaultPassword, 'nn6688');
    });
  });
}
