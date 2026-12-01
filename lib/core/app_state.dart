import 'package:flutter/foundation.dart';

/// 登录 / 泡泡状态（只在主 App 内使用）
class AppState extends ChangeNotifier {
  bool _authenticated = false;
  bool _mustChangePassword = false;
  bool _aiEnabled = false;
  String _bubbleText = '';
  String _bubbleGuess = '';
  String _lastNeutralText = '有一个泡泡想给你～';

  bool get authenticated => _authenticated;
  bool get mustChangePassword => _mustChangePassword;
  bool get aiEnabled => _aiEnabled;
  String get bubbleText => _bubbleText;
  String get bubbleGuess => _bubbleGuess;
  String get lastNeutralText => _lastNeutralText;

  void setAuthenticated(bool value, {bool mustChangePassword = false}) {
    _authenticated = value;
    _mustChangePassword = mustChangePassword;
    notifyListeners();
  }

  void setAiEnabled(bool value) {
    _aiEnabled = value;
    notifyListeners();
  }

  /// 备忘泡泡：未登录时只显示中性文案，不泄露任何内容。
  void showBubble({required String text, String guess = ''}) {
    if (!_authenticated) {
      _bubbleText = _lastNeutralText;
      _bubbleGuess = '';
    } else {
      _bubbleText = text;
      _bubbleGuess = guess;
    }
    notifyListeners();
  }

  void clearBubble() {
    _bubbleText = '';
    _bubbleGuess = '';
    notifyListeners();
  }
}
