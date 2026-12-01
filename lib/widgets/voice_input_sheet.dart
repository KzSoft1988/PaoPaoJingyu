import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart';
import '../core/constants.dart';

/// 通用语音输入面板：返回识别到的文字；用户取消返回 null。
Future<String?> showVoiceInputSheet(
  BuildContext context, {
  String title = '语音输入',
  String hint = '说出来，小鲸鱼帮你写下来～',
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _VoiceSheet(title: title, hint: hint),
  );
}

class _VoiceSheet extends StatefulWidget {
  final String title;
  final String hint;
  const _VoiceSheet({required this.title, required this.hint});

  @override
  State<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends State<_VoiceSheet> {
  final SpeechToText _speech = SpeechToText();
  final TextEditingController _ctrl = TextEditingController();
  bool _ready = false;
  bool _listening = false;
  bool _autoRestart = true;
  String _status = '正在准备语音识别…';
  String? _localeId;
  int _retry = 0;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    final status = await Permission.microphone.request();
    if (!mounted) return;
    if (status.isPermanentlyDenied) {
      setState(() => _status = '麦克风权限被永久拒绝，请到系统设置开启');
      await openAppSettings();
      return;
    }
    if (!status.isGranted) {
      setState(() => _status = '需要麦克风权限才能语音输入哦');
      return;
    }

    final ok = await _speech.initialize(
      onStatus: (s) {
        if (!mounted) return;
        setState(() {
          _listening = s == 'listening';
          if (s == 'listening') {
            _status = '正在听…说完点「使用文字」';
          } else if (s == 'done') {
            _status = '说完了，点「使用文字」吧～';
          } else if (s == 'notListening') {
            _status = _ctrl.text.trim().isEmpty
                ? '没听到声音，点话筒再说一次～'
                : '已停止，点「使用文字」或话筒继续';
            // 自动重听：识别到内容但停顿导致中断时，继续听以拼接后续语句。
            if (_autoRestart && _ctrl.text.trim().isNotEmpty && _ready) {
              Future.delayed(const Duration(milliseconds: 300), () {
                if (mounted && _ready && !_listening) _startListening();
              });
            }
          }
        });
      },
      onError: (e) {
        if (!mounted) return;
        setState(() {
          _listening = false;
          final msg = e.errorMsg ?? '';
          if (msg.toLowerCase().contains('no speech') ||
              msg.toLowerCase().contains('nospeech')) {
            _status = '没听清，点话筒再说一次～';
          } else if (msg.toLowerCase().contains('network') ||
              msg.toLowerCase().contains('error 4')) {
            _status = '语音服务需要联网，请检查网络后重试';
          } else {
            _status = '识别中断（$msg），点话筒重试';
          }
        });
      },
    );
    if (!mounted) return;
    if (!ok) {
      setState(() => _status = '这台设备没有可用的语音识别服务，请直接输入文字');
      return;
    }

    // 关键修复：不要硬编码 zh_CN。读取设备实际支持的 locale，优先中文，
    // 否则用系统默认（不传 localeId），避免部分手机因 locale 不存在而识别失败。
    String? chosen;
    try {
      final locales = await _speech.locales();
      for (final l in locales) {
        final id = l.localeId.toLowerCase().replaceAll('-', '_');
        if (id.startsWith('zh')) {
          chosen = l.localeId;
          break;
        }
      }
    } catch (_) {}
    if (!mounted) return;
    _localeId = chosen;

    setState(() {
      _ready = true;
      _status = chosen == null
          ? '点话筒开始说话～（用系统默认语音）'
          : '点话筒开始说话～（中文识别）';
    });
    await _startListening();
  }

  Future<void> _startListening() async {
    if (!_ready) return;
    if (_speech.isListening) {
      await _speech.stop();
    }
    setState(() {
      _listening = true;
      _status = '正在听…说完点「使用文字」';
    });
    // 拼接模式：不清空已识别文字，让用户可继续补充。
    final existing = _ctrl.text;
    try {
      await _speech.listen(
        onResult: (result) {
          if (!mounted) return;
          final words = result.recognizedWords;
          if (words.isEmpty) return;
          setState(() {
            // finalResult 时以词为准；partial 时保留已有内容避免抖动。
            _ctrl.text = result.finalResult
                ? (existing.isEmpty ? words : '$existing$words')
                : words;
            _retry = 0;
          });
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          // 放宽停顿超时与总时长，避免说慢一点就被切断。
          listenFor: const Duration(seconds: 60),
          pauseFor: const Duration(seconds: 5),
          localeId: _localeId,
        ),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _listening = false;
        _status = '启动语音失败，请点话筒重试或直接输入文字';
      });
    }
  }

  Future<void> _finish() async {
    if (_listening) await _speech.stop();
    final text = _ctrl.text.trim();
    if (mounted) Navigator.pop(context, text.isEmpty ? null : text);
  }

  @override
  void dispose() {
    _speech.stop();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottom),
      child: Container(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: const BoxDecoration(
          color: Color(0xFFFFFDF8),
          borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFDDE9F5),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Icon(Icons.mic, color: AppColors.blue),
                const SizedBox(width: 8),
                Text(widget.title,
                    style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navy)),
              ],
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _ctrl,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: widget.hint,
                suffixIcon: _ctrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        tooltip: '清空文字',
                        onPressed: () => setState(() => _ctrl.clear()),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  _listening ? Icons.graphic_eq : Icons.mic_none,
                  size: 16,
                  color: _listening ? Colors.pinkAccent : AppColors.textSecondary,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(_status,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context, null),
                  child: const Text('取消'),
                ),
                const SizedBox(width: 8),
                IconButton(
                  onPressed: _ready
                      ? () async {
                          if (_listening) {
                            await _speech.stop();
                          } else {
                            await _startListening();
                          }
                        }
                      : () => _init(),
                  tooltip: _ready ? '重新听' : '重试初始化',
                  icon: Icon(_listening ? Icons.stop_circle : Icons.mic,
                      color: AppColors.blue, size: 30),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _finish,
                  style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
                  child: const Text('使用文字'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
