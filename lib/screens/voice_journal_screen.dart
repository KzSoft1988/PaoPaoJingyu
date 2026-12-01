import 'dart:async';
import 'dart:io';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:uuid/uuid.dart';

import '../core/constants.dart';
import '../data/database.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

class _VoiceNote {
  final String id;
  final String path;
  final int durationSec;
  final DateTime createdAt;
  _VoiceNote({
    required this.id,
    required this.path,
    required this.durationSec,
    required this.createdAt,
  });

  factory _VoiceNote.fromRow(Map<String, dynamic> row) => _VoiceNote(
        id: row['id'] as String,
        path: row['path'] as String,
        durationSec: (row['duration_sec'] as int?) ?? 0,
        createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      );
}

/// 睡前语音小结：录 30 秒「今天怎么样」，本地保存，可回放删除。
class VoiceJournalScreen extends StatefulWidget {
  const VoiceJournalScreen({super.key});

  @override
  State<VoiceJournalScreen> createState() => _VoiceJournalScreenState();
}

class _VoiceJournalScreenState extends State<VoiceJournalScreen> {
  final AudioRecorder _recorder = AudioRecorder();
  final AudioPlayer _player = AudioPlayer();
  final _uuid = const Uuid();
  List<_VoiceNote> _notes = [];
  bool _recording = false;
  bool _loaded = false;
  int _elapsed = 0;
  Timer? _timer;
  String? _currentPath;
  String? _playingId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    _player.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = context.read<AppDatabase>();
    final rows = await db.database.then((d) =>
        d.query('voice_notes', orderBy: 'created_at DESC'));
    if (!mounted) return;
    setState(() {
      _notes = rows.map(_VoiceNote.fromRow).toList();
      _loaded = true;
    });
  }

  Future<void> _start() async {
    final status = await Permission.microphone.request();
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('需要麦克风权限才能录音哦～')),
        );
      }
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    final voiceDir = Directory(p.join(dir.path, 'voice_notes'));
    if (!await voiceDir.exists()) await voiceDir.create(recursive: true);
    final path = p.join(voiceDir.path, '${_uuid.v4()}.m4a');
    await _recorder.start(
      const RecordConfig(
        encoder: AudioEncoder.aacLc,
        bitRate: 64000,
        sampleRate: 22050,
      ),
      path: path,
    );
    _currentPath = path;
    _elapsed = 0;
    setState(() => _recording = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      setState(() => _elapsed++);
      if (_elapsed >= 30) _stop();
    });
  }

  Future<void> _stop() async {
    _timer?.cancel();
    final path = await _recorder.stop();
    if (path != null && await File(path).exists()) {
      final db = context.read<AppDatabase>();
      await db.database.then((d) => d.insert('voice_notes', {
            'id': _uuid.v4(),
            'path': path,
            'duration_sec': _elapsed,
            'created_at': DateTime.now().millisecondsSinceEpoch,
          }));
    }
    _currentPath = null;
    if (mounted) setState(() => _recording = false);
    await _load();
  }

  Future<void> _play(_VoiceNote note) async {
    if (_playingId == note.id) {
      await _player.stop();
      if (mounted) setState(() => _playingId = null);
      return;
    }
    try {
      await _player.play(DeviceFileSource(note.path));
      if (mounted) setState(() => _playingId = note.id);
      _player.onPlayerComplete.listen((_) {
        if (mounted) setState(() => _playingId = null);
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('这段录音打不开了～')),
        );
      }
    }
  }

  Future<void> _delete(_VoiceNote note) async {
    try {
      final f = File(note.path);
      if (await f.exists()) await f.delete();
    } catch (_) {}
    final db = context.read<AppDatabase>();
    await db.database.then((d) =>
        d.delete('voice_notes', where: 'id = ?', whereArgs: [note.id]));
    await _load();
  }

  String _timeLabel(DateTime t) {
    final now = DateTime.now();
    final sameDay = t.year == now.year && t.month == now.month && t.day == now.day;
    final hm = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (sameDay) return '今天 $hm';
    return '${t.month}月${t.day}日 $hm';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('睡前语音小结'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 30),
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.92),
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  const StaticCharacter(state: CharacterState.sleepy, size: 90),
                  const SizedBox(height: 6),
                  const Text(
                    '睡前，和小鲸鱼说说话',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '录下今天的心情，最多 30 秒。声音只存这台设备。',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 18),
                  GestureDetector(
                    onTap: _recording ? _stop : _start,
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _recording ? Colors.pinkAccent : AppColors.blue,
                        boxShadow: [
                          BoxShadow(
                            color: (_recording ? Colors.pinkAccent : AppColors.blue)
                                .withOpacity(0.35),
                            blurRadius: 16,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: Icon(
                        _recording ? Icons.stop : Icons.mic,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _recording
                        ? '正在录… $_elapsed / 30 秒（点一下结束）'
                        : '点一下开始录音',
                    style: TextStyle(
                      fontSize: 13,
                      color: _recording ? Colors.pinkAccent : AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                const Icon(Icons.audiotrack, size: 18, color: AppColors.blue),
                const SizedBox(width: 6),
                Text(
                  '已保存 ${_notes.length} 段小结',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!_loaded)
              const Center(child: CircularProgressIndicator())
            else if (_notes.isEmpty)
              Container(
                padding: const EdgeInsets.all(28),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.75),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Text(
                  '还没有录音，今晚试试吧～',
                  style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
                ),
              )
            else
              for (final note in _notes)
                Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.92),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () => _play(note),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.sky.withOpacity(0.25),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            _playingId == note.id ? Icons.stop : Icons.play_arrow,
                            color: AppColors.blue,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_timeLabel(note.createdAt),
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.navy)),
                            Text('${note.durationSec} 秒',
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Colors.pinkAccent),
                        onPressed: () => _delete(note),
                      ),
                    ],
                  ),
                ),
            const SizedBox(height: 8),
            const Text(
              '提示：录音功能需要麦克风权限，首次点击录音时会向你申请。',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
