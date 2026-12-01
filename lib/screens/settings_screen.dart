import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../ai/deepseek_service.dart';
import '../core/app_state.dart';
import '../core/constants.dart';
import '../security/session_service.dart';
import '../widgets/cute_background.dart';
import 'change_password_screen.dart';
import 'permissions_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _aiEnabled = false;
  bool _hasKey = false;
  bool _requireEveryTime = false;
  String _version = '';

  @override
  void initState() {
    super.initState();
    context.read<SessionService>().loadMode().then((_) {
      if (mounted) setState(() => _requireEveryTime = context.read<SessionService>().requireEveryTime);
    });
    _load();
    PackageInfo.fromPlatform()
        .then((info) {
          if (mounted) setState(() => _version = info.version);
        })
        .catchError((_) {});
  }

  Future<void> _load() async {
    final ai = context.read<DeepSeekService>();
    final enabled = await ai.isEnabled();
    final hasKey = await ai.hasKey();
    if (!mounted) return;
    setState(() {
      _aiEnabled = enabled;
      _hasKey = hasKey;
      context.read<AppState>().setAiEnabled(enabled);
    });
  }

  Future<void> _toggleAi(bool value) async {
    final ai = context.read<DeepSeekService>();
    if (value && !_hasKey) {
      final go = await showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('先填 DeepSeek API Key'),
          content: const Text(
            'AI 情感增强需要你自己的 DeepSeek API Key。小鲸鱼会把它加密存在本机，不会上传或写进代码。',
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('去获取 Key'),
            ),
          ],
        ),
      );
      if (go == true) {
        await launchUrl(
          Uri.parse('https://platform.deepseek.com/api_keys'),
          mode: LaunchMode.externalApplication,
        );
      }
      return;
    }
    await ai.setEnabled(value);
    if (mounted) {
      setState(() => _aiEnabled = value);
      context.read<AppState>().setAiEnabled(value);
    }
  }

  Future<void> _openKeyDialog() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => const _ApiKeyDialog(),
    );
    if (saved == true && mounted) {
      setState(() => _hasKey = true);
      _validateInBackground();
    }
  }

  /// 校验完全放到后台：弹窗立即关闭，结果用消息条通知，绝不阻塞界面。
  Future<void> _validateInBackground() async {
    final key = await context.read<DeepSeekService>().getKey();
    if (key == null || key.isEmpty || !mounted) return;
    final result = await context.read<DeepSeekService>().validateKey(key).timeout(
          const Duration(seconds: 12),
          onTimeout: () => (ok: false, message: '校验超时，网络可能不通'),
        );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          result.ok
              ? 'DeepSeek 连接成功，Key 可用'
              : 'Key 已保存，校验未通过：${result.message}',
        ),
        duration: const Duration(seconds: 5),
      ),
    );
  }

  Future<void> _setRequireEveryTime(bool value) async {
    await context.read<SessionService>().setRequireEveryTime(value);
    if (!mounted) return;
    setState(() => _requireEveryTime = value);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(value
            ? '已设为每次登录都需要暗号'
            : '已设为 7 天免登录'),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('设置')),
      body: ListView(
        padding: EdgeInsets.fromLTRB(
          16, 12, 16, 32 + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          CuteCard(
            color: const Color(0xFFFFF3E0),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: Image.asset(
                    'assets/images/login_character.png',
                    width: 54,
                    height: 54,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 14),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('小鲸鱼的设置',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.navy)),
                      SizedBox(height: 4),
                      Text('按自己的喜好，把她调成你喜欢的样子～',
                          style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const _SectionTitle('AI 情感增强', Icons.auto_awesome),
          CuteCard(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: Column(
              children: [
                SwitchListTile(
                  title: const Text('开启 AI 改写'),
                  subtitle: const Text('DeepSeek Flash · 超时自动降级本地文案'),
                  value: _aiEnabled,
                  onChanged: _toggleAi,
                ),
                const Divider(height: 1, color: AppColors.divider),
                ListTile(
                  leading: const Icon(Icons.key_outlined, color: AppColors.blue),
                  title: Text(_hasKey ? 'API Key 已保存 ✓' : '填入 DeepSeek API Key'),
                  subtitle: const Text('加密存于本机安全存储，不写入源码'),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  onTap: _openKeyDialog,
                ),
                if (_hasKey)
                  ListTile(
                    leading: const Icon(Icons.delete_outline, color: Colors.pinkAccent),
                    title: const Text('删除 API Key'),
                    onTap: () async {
                      await context.read<DeepSeekService>().deleteKey();
                      if (mounted) setState(() => _hasKey = false);
                    },
                  ),
              ],
            ),
          ),
          const _SectionTitle('隐私与安全', Icons.lock_outline),
          CuteCard(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.password_outlined, color: AppColors.blue),
                  title: const Text('修改暗号'),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => ChangePasswordScreen(
                        onDone: () => Navigator.of(context).pop(),
                        showSkip: true,
                      ),
                    ),
                  ),
                ),
                const Divider(height: 1, color: AppColors.divider),
                ListTile(
                  leading: const Icon(Icons.lock_outline, color: AppColors.blue),
                  title: const Text('立即锁定'),
                  trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
                  onTap: () {
                    // 由 HomeScreen 的 FAB 触发；此处返回上一页交由 AuthGate 处理。
                    Navigator.of(context).maybePop();
                  },
                ),
              ],
            ),
          ),
          const _SectionTitle('登录方式', Icons.login_outlined),
          CuteCard(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: Column(
              children: [
                RadioListTile<bool>(
                  value: false,
                  groupValue: _requireEveryTime,
                  onChanged: (v) => _setRequireEveryTime(v ?? false),
                  activeColor: AppColors.blue,
                  title: const Text('7 天免登录'),
                  subtitle: const Text('7 天内打开小鲸鱼，不用重复输暗号'),
                ),
                const Divider(height: 1, color: AppColors.divider),
                RadioListTile<bool>(
                  value: true,
                  groupValue: _requireEveryTime,
                  onChanged: (v) => _setRequireEveryTime(v ?? true),
                  activeColor: AppColors.blue,
                  title: const Text('每次登录都需要暗号'),
                  subtitle: const Text('每次打开都要确认是你，更安心'),
                ),
              ],
            ),
          ),
          const _SectionTitle('通知与保活', Icons.notifications_none_outlined),
          CuteCard(
            padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
            child: ListTile(
              leading: const Icon(Icons.app_settings_alt_outlined, color: AppColors.blue),
              title: const Text('权限与保活引导'),
              subtitle: const Text('通知 · 电池白名单 · OEM 自启动'),
              trailing: const Icon(Icons.chevron_right, color: AppColors.textSecondary),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PermissionsScreen()),
              ),
            ),
          ),
          const _SectionTitle('关于', Icons.info_outline),
          CuteCard(
            child: ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.info_outline, color: AppColors.blue),
              title: Text(_version.isEmpty
                  ? '泡泡鲸鱼'
                  : '泡泡鲸鱼 v$_version'),
              subtitle: Text(_requireEveryTime
                  ? '个人侧载版 · 数据只在本机 · 每次登录需暗号'
                  : '个人侧载版 · 数据只在本机 · 7 天免登录'),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionTitle(this.title, this.icon);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: AppColors.sky.withOpacity(0.18),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 18, color: AppColors.blue),
          ),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(
                  fontSize: 15, fontWeight: FontWeight.bold, color: AppColors.navy)),
        ],
      ),
    );
  }
}

/// Key 输入弹窗：只负责保存，校验放到后台，界面永不转圈。
class _ApiKeyDialog extends StatefulWidget {
  const _ApiKeyDialog();

  @override
  State<_ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<_ApiKeyDialog> {
  final _ctrl = TextEditingController();
  String _status = '保存后会在后台悄悄校验，结果用消息提示你；离线也能先保存。';

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _saveOnly() async {
    final key = _ctrl.text.trim();
    if (key.isEmpty) {
      setState(() => _status = '请先粘贴 Key 哦～');
      return;
    }
    setState(() => _status = '正在保存…');
    try {
      await context.read<DeepSeekService>().saveKey(key);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context, true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Key 已保存，正在后台校验')),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _status = '保存失败：$e，请重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Row(
        children: [
          Icon(Icons.key_outlined, color: AppColors.blue),
          SizedBox(width: 8),
          Text('DeepSeek API Key'),
        ],
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _ctrl,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'sk-...',
              hintText: '粘贴你的 Key',
            ),
          ),
          const SizedBox(height: 12),
          Text(
            _status,
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('取消'),
        ),
        FilledButton(
          onPressed: _saveOnly,
          child: const Text('保存'),
        ),
      ],
    );
  }
}
