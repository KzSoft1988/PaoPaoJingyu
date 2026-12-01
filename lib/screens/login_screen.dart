import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../security/auth_service.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';
import 'change_password_screen.dart';
import 'recovery_screen.dart';

class LoginScreen extends StatefulWidget {
  final void Function(bool mustChangePassword) onAuthenticated;
  const LoginScreen({super.key, required this.onAuthenticated});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _passCtrl = TextEditingController();
  bool _obscure = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _passCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    // 不再需要用户名：固定使用默认账户，用户只需输入暗号。
    final result = await context.read<AuthService>().login(
          AuthService.defaultUsername,
          _passCtrl.text,
        );
    if (!mounted) return;
    setState(() => _busy = false);

    if (result.locked) {
      setState(() => _error = result.message);
      return;
    }
    if (!result.success) {
      final suffix = result.remainingAttempts != null
          ? '（还可尝试 ${result.remainingAttempts} 次）'
          : '';
      setState(() => _error = '${result.message}$suffix');
      return;
    }

    if (result.mustChangePassword) {
      final changed = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => ChangePasswordScreen(
            onDone: () => Navigator.of(context).pop(true),
          ),
        ),
      );
      if (changed == true && mounted) {
        widget.onAuthenticated(false);
      }
    } else {
      widget.onAuthenticated(false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CuteBackground(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.lg, vertical: AppSpacing.md),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 400),
                child: CuteCard(
                  padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 柔和光晕 + 静态立绘（不做位移/呼吸动画）
                      Container(
                        width: 172,
                        height: 172,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              AppColors.sky.withOpacity(0.28),
                              AppColors.mint.withOpacity(0.10),
                              Colors.transparent,
                            ],
                            stops: const [0.0, 0.6, 1.0],
                          ),
                        ),
                        child: const Center(
                          child: StaticCharacter(
                            state: CharacterState.idle,
                            assetPath: 'assets/images/login_character.png',
                            size: 150,
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppStrings.appName,
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                              color: AppColors.navy,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1,
                            ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '你的小小秘密基地',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 13,
                          letterSpacing: 0.5,
                        ),
                      ),
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 9),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF3E0),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text('🧸', style: TextStyle(fontSize: 15)),
                            const SizedBox(width: 6),
                            Text(
                              '欢迎回来呀，小鲸鱼在等你～',
                              style: const TextStyle(
                                color: AppColors.navy,
                                fontSize: 12.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _passCtrl,
                        obscureText: _obscure,
                        decoration: InputDecoration(
                          labelText: '暗号',
                          hintText: '输入只有你知道的暗号',
                          prefixIcon: const Icon(Icons.key_outlined,
                              color: AppColors.blue),
                          suffixIcon: IconButton(
                            icon: Icon(_obscure
                                ? Icons.visibility_off_outlined
                                : Icons.visibility_outlined),
                            onPressed: () =>
                                setState(() => _obscure = !_obscure),
                          ),
                        ),
                        onSubmitted: (_) => _login(),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 9),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFEBEF),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            _error!,
                            style: const TextStyle(
                                color: Color(0xFFB45468), fontSize: 12.5),
                          ),
                        ),
                      ],
                      const SizedBox(height: 22),
                      SizedBox(
                        width: double.infinity,
                        height: 52,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(
                              colors: [AppColors.blue, Color(0xFF7EC4F0)],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.sky.withOpacity(0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 5),
                              ),
                            ],
                          ),
                          child: FilledButton(
                            onPressed: _busy ? null : _login,
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                            ),
                            child: _busy
                                ? const SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white),
                                  )
                                : const Text(
                                    '轻轻推开门',
                                    style: TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w600),
                                  ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const RecoveryScreen(),
                          ),
                        ),
                        child: const Text('忘记暗号了？',
                            style: TextStyle(color: AppColors.blue)),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        '这里只属于你 · 数据都留在这台设备上',
                        style: TextStyle(
                            color: AppColors.textSecondary, fontSize: 11.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
