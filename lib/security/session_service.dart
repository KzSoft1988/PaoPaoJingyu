import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 免登录会话：登录成功后 7 天内打开 App 无需再次输密码（滑动窗口，
/// 每次使用都会续期）；连续 7 天未使用才需要重新登录。
/// 会话有效期落盘，进程重建 / 通知点击也不会误跳登录页。
class SessionService with WidgetsBindingObserver {
  static const timeout = Duration(days: 7);
  static const _kValidUntil = 'session.valid_until';
  static const _kRequireEveryTime = 'session.require_every_time';

  final void Function() onTimeout;
  DateTime? _backgroundAt;
  Timer? _timer;
  bool _locked = false;
  bool _started = false;
  bool _suspended = false;
  bool _requireEveryTime = false;

  SessionService({required this.onTimeout});

  bool get isLocked => _locked;

  /// true = 每次打开 App 都要输暗号；false = 7 天滑动窗口免登录。
  bool get requireEveryTime => _requireEveryTime;

  /// 从本机读取验证模式（启动时调用）。
  Future<void> loadMode() async {
    final prefs = await SharedPreferences.getInstance();
    _requireEveryTime = prefs.getBool(_kRequireEveryTime) ?? false;
  }

  /// 切换验证模式并立即生效。
  Future<void> setRequireEveryTime(bool value) async {
    _requireEveryTime = value;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kRequireEveryTime, value);
    if (value) {
      // 改为"每次都要暗号"时立刻清掉已有窗口，下次启动必须验证。
      await prefs.remove(_kValidUntil);
    } else if (!_locked) {
      await _extend();
    }
  }

  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
  }

  /// App 启动时读取上次的会话有效期。true = 仍在 7 天免登录窗口内，直接进主页。
  Future<bool> restore() async {
    final prefs = await SharedPreferences.getInstance();
    _requireEveryTime = prefs.getBool(_kRequireEveryTime) ?? false;
    if (_requireEveryTime) {
      // 每次都要暗号：忽略并清掉任何残留的免登录窗口。
      await prefs.remove(_kValidUntil);
      _locked = true;
      _backgroundAt = null;
      return false;
    }
    final until = prefs.getInt(_kValidUntil) ?? 0;
    final valid = until > DateTime.now().millisecondsSinceEpoch;
    _locked = !valid;
    _backgroundAt = null;
    return valid;
  }

  Future<void> unlock() async {
    _locked = false;
    _backgroundAt = null;
    _timer?.cancel();
    _timer = null;
    if (_requireEveryTime) {
      // 不留持久化窗口：下次冷启动仍然要输暗号。
      await _clear();
    } else {
      await _extend();
    }
  }

  /// 用户主动锁定：立即清掉持久化窗口。
  Future<void> lockNow() async {
    await _clear();
    _expire();
  }

  /// 正在申请系统权限 / 停留在系统设置页：暂停后台计时，避免"授权回来就要重新输密码"。
  void suspendLock() {
    _suspended = true;
    _backgroundAt = null;
    _timer?.cancel();
    _timer = null;
  }

  /// 从系统设置返回：恢复计时并给一个全新的 7 天免登录窗口。
  void resumeLock() {
    if (!_suspended) return;
    _suspended = false;
    _backgroundAt = null;
    if (!_locked) _extend();
  }

  /// 点击泡泡通知进入 App：视为一次主动使用，续期。
  void noteNotificationTap() {
    if (!_locked) _extend();
  }

  void _expire() {
    _locked = true;
    _clear();
    onTimeout();
  }

  Future<void> _extend() async {
    if (_requireEveryTime) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(
      _kValidUntil,
      DateTime.now().add(timeout).millisecondsSinceEpoch,
    );
  }

  Future<void> _clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kValidUntil);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_suspended) {
      // 系统权限弹窗 / 系统设置期间不计时。
      if (state == AppLifecycleState.resumed) _backgroundAt = null;
      return;
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached ||
        state == AppLifecycleState.hidden) {
      _backgroundAt = DateTime.now();
      _timer?.cancel();
      _timer = Timer(timeout, () {
        if (_backgroundAt != null && !_locked) {
          _expire();
        }
      });
    } else if (state == AppLifecycleState.resumed) {
      _timer?.cancel();
      _timer = null;
      if (_backgroundAt != null && !_locked) {
        final elapsed = DateTime.now().difference(_backgroundAt!);
        if (elapsed >= timeout) {
          _expire();
          _backgroundAt = null;
          return;
        }
      }
      _backgroundAt = null;
      if (!_locked) _extend();
    }
  }

  void dispose() {
    if (_started) WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _started = false;
  }
}
