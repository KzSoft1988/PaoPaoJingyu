import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../security/auth_service.dart';

class RecoveryScreen extends StatefulWidget {
  const RecoveryScreen({super.key});

  @override
  State<RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<RecoveryScreen> {
  bool _hasRecovery = false;
  final _codeCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  String? _error;
  bool _confirmWipe = false;

  @override
  void initState() {
    super.initState();
    context.read<AuthService>().hasRecoveryCode().then((v) {
      if (mounted) setState(() => _hasRecovery = v);
    });
  }

  @override
  void dispose() {
    _codeCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  Future<void> _reset() async {
    if (_codeCtrl.text.trim().isEmpty || _newPassCtrl.text.length < 6) {
      setState(() => _error = '请填写恢复码和至少 6 位的新暗号');
      return;
    }
    try {
      await context.read<AuthService>().resetWithRecoveryCode(
            _codeCtrl.text.trim().toUpperCase(),
            _newPassCtrl.text,
          );
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      setState(() => _error = '恢复码无效');
    }
  }

  Future<void> _wipe() async {
    await context.read<AppDatabase>().wipeAll();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('找回访问')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Icon(Icons.lock_outline, size: 56, color: AppColors.blue),
            const SizedBox(height: 16),
            if (_hasRecovery) ...[
              const Text('用恢复码重置', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              TextField(
                controller: _codeCtrl,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(labelText: '8 位恢复码'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                decoration: const InputDecoration(labelText: '新暗号（至少 6 位）'),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 20),
              FilledButton(
                onPressed: _reset,
                style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
                child: const Text('重置暗号'),
              ),
            ] else ...[
              const Text(
                '没有可用的恢复码',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                '为了隐私安全，只能重置暗号并清空全部本地数据（备忘录与歌单都会消失）。',
                style: TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              if (!_confirmWipe)
                OutlinedButton(
                  onPressed: () => setState(() => _confirmWipe = true),
                  style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                  child: const Text('重置暗号并清空全部数据'),
                )
              else
                Column(
                  children: [
                    const Text('此操作不可撤销，确定继续吗？',
                        style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _wipe,
                      style: FilledButton.styleFrom(backgroundColor: Colors.red),
                      child: const Text('确认清空并重置'),
                    ),
                  ],
                ),
            ],
          ],
        ),
      ),
    );
  }
}
