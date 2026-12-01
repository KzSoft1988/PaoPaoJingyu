import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../security/session_service.dart';
import '../widgets/cute_background.dart';

class PermissionsScreen extends StatefulWidget {
  const PermissionsScreen({super.key});

  @override
  State<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends State<PermissionsScreen> {
  bool _notification = false;
  bool _battery = false;
  bool _microphone = false;
  late final SessionService _session;

  @override
  void initState() {
    super.initState();
    _session = context.read<SessionService>();
    // 系统权限页可能停留很久，期间暂停免登录会话计时。
    _session.suspendLock();
    _check();
  }

  @override
  void dispose() {
    _session.resumeLock();
    super.dispose();
  }

  Future<void> _check() async {
    final notification = await Permission.notification.isGranted;
    final battery = await Permission.ignoreBatteryOptimizations.isGranted;
    final microphone = await Permission.microphone.isGranted;
    if (!mounted) return;
    setState(() {
      _notification = notification;
      _battery = battery;
      _microphone = microphone;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('权限与保活引导')),
      body: CuteBackground(
        withBubbles: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          children: [
            CuteCard(
              color: const Color(0xFFFFF3E0),
              child: Row(
                children: [
                  Image.asset('assets/images/login_character.png', width: 56, height: 56),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      '个人手机上，系统仍会限制后台。下面几项打开后，小鲸鱼才能一直陪着你。',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            _item(
              icon: Icons.notifications_none_outlined,
              title: '通知权限（Android 13+）',
              desc: '到时才能弹出泡泡提醒',
              granted: _notification,
              onTap: () async {
                await Permission.notification.request();
                await _check();
              },
            ),
            _item(
              icon: Icons.battery_saver_outlined,
              title: '电池优化白名单',
              desc: '让定时提醒在后台也能准时送达',
              granted: _battery,
              onTap: () async {
                await Permission.ignoreBatteryOptimizations.request();
                await _check();
              },
            ),
            _item(
              icon: Icons.mic_none_outlined,
              title: '麦克风权限',
              desc: '语音输入备忘与歌单时使用',
              granted: _microphone,
              onTap: () async {
                await Permission.microphone.request();
                await _check();
              },
            ),
            CuteCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text('厂商省电设置（需手动）',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text(
                    '小米 / 红米：设置 → 应用设置 → 应用管理 → 泡泡鲸鱼 → '
                    '省电策略 → 无限制；并开启「自启动」。\n\n'
                    '华为：设置 → 应用 → 应用启动管理 → 关闭自动管理，'
                    '手动允许自启动 / 关联启动 / 后台活动。\n\n'
                    'OPPO / vivo：设置 → 应用管理 → 泡泡鲸鱼 → '
                    '耗电管理 → 允许后台运行 / 自启动。',
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                      height: 1.6,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _item({
    required IconData icon,
    required String title,
    required String desc,
    required bool granted,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: CuteCard(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: AppColors.sky.withOpacity(0.18),
            child: Icon(icon, color: AppColors.blue),
          ),
          title: Text(title),
          subtitle: Text(desc),
          trailing: granted
              ? const Icon(Icons.check_circle, color: Colors.green)
              : const Text('去开启', style: TextStyle(color: AppColors.blue)),
          onTap: onTap,
        ),
      ),
    );
  }
}
