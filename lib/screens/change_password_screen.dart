import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../widgets/static_character.dart';
import '../core/constants.dart';
import '../security/auth_service.dart';

class ChangePasswordScreen extends StatefulWidget {
  final VoidCallback onDone;
  final bool showSkip;

  const ChangePasswordScreen({
    super.key,
    required this.onDone,
    this.showSkip = false,
  });

  @override
  State<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends State<ChangePasswordScreen> {
  final _ctrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  String? _error;
  String? _recoveryCode;
  bool _busy = false;

  @override
  void dispose() {
    _ctrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_ctrl.text.length < 6) {
      setState(() => _error = '暗号至少 6 位');
      return;
    }
    if (_ctrl.text != _confirmCtrl.text) {
      setState(() => _error = '两次输入不一致');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final auth = context.read<AuthService>();
      // 一次调用完成暗号派生 + 恢复码生成，返回明文恢复码供展示。
      // 任何异常都会进入 catch，绝不把 _busy 永久留在 true（按钮一直转圈）。
      final code = await auth.changePassword(_ctrl.text);
      if (!mounted) return;
      setState(() => _recoveryCode = code);
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst(RegExp(r'^\w+Exception:\s*'), '');
      setState(() => _error = '保存失败：$msg，请重试');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope<Object?>(
      canPop: widget.showSkip,
      child: Scaffold(
        appBar: AppBar(title: const Text('设置新暗号')),
        body: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: _recoveryCode != null ? _recoveryView() : _formView(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const StaticCharacter(state: CharacterState.waiting, size: 100),
        const SizedBox(height: 16),
        Text(
          '第一次见面，帮小鲸鱼把门锁好吧',
          style: Theme.of(context).textTheme.titleMedium,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          '新暗号只有你自己知道；同时会生成一次性恢复码。',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 24),
        TextField(
          controller: _ctrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: '新暗号',
            prefixIcon: Icon(Icons.lock_outline),
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _confirmCtrl,
          obscureText: true,
          decoration: const InputDecoration(
            labelText: '再输入一次',
            prefixIcon: Icon(Icons.lock_reset_outlined),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 12),
          Text(_error!, style: const TextStyle(color: Colors.red, fontSize: 13)),
        ],
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: _busy ? null : _submit,
            style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
            child: _busy
                ? const CircularProgressIndicator(strokeWidth: 2)
                : const Text('保存并生成恢复码'),
          ),
        ),
        if (widget.showSkip)
          TextButton(onPressed: widget.onDone, child: const Text('暂时跳过')),
      ],
    );
  }

  Widget _recoveryView() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const StaticCharacter(state: CharacterState.happy, size: 100),
        const SizedBox(height: 16),
        const Text(
          '记下这个恢复码',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const Text(
          '忘记暗号时可以用它重置。小鲸鱼只保存它的哈希，无法再次展示。',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 20),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.yellow),
          ),
          child: Text(
            _recoveryCode!,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: 4,
              color: AppColors.navy,
            ),
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: FilledButton(
            onPressed: widget.onDone,
            style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('我记好了，进入小鲸鱼'),
          ),
        ),
      ],
    );
  }
}
