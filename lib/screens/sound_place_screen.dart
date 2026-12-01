import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../audio/local_audio_service.dart';
import '../core/constants.dart';
import '../widgets/cute_background.dart';

class _SoundPlace {
  final String id;
  final String song;
  final String place;
  final String mood;
  final int createdAt;

  const _SoundPlace({
    required this.id,
    required this.song,
    required this.place,
    required this.mood,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'song': song,
        'place': place,
        'mood': mood,
        'createdAt': createdAt,
      };

  factory _SoundPlace.fromJson(Map<String, dynamic> j) => _SoundPlace(
        id: j['id'] as String,
        song: j['song'] as String,
        place: j['place'] as String,
        mood: (j['mood'] as String?) ?? '',
        createdAt: j['createdAt'] as int,
      );
}

/// 耳机里的地点：听歌时记下“歌 + 地点 + 一句心情”，慢慢攒成私人声音地图。
/// 这里只是地点标签的清单，不绘制真实地图、不联网、不定位。
class SoundPlaceScreen extends StatefulWidget {
  const SoundPlaceScreen({super.key});

  @override
  State<SoundPlaceScreen> createState() => _SoundPlaceScreenState();
}

class _SoundPlaceScreenState extends State<SoundPlaceScreen> {
  static const _key = 'sound_places_v1';

  final _songCtrl = TextEditingController();
  final _placeCtrl = TextEditingController();
  final _moodCtrl = TextEditingController();
  final List<_SoundPlace> _notes = [];

  @override
  void initState() {
    super.initState();
    _songCtrl.text = _currentSongLabel();
    _load();
  }

  @override
  void dispose() {
    _songCtrl.dispose();
    _placeCtrl.dispose();
    _moodCtrl.dispose();
    super.dispose();
  }

  String _currentSongLabel() {
    final audio = LocalAudioService.shared;
    final id = audio.currentItemId;
    if (id == null) return '';
    for (final q in audio.queue) {
      if (q.id != id) continue;
      final artist = q.artist;
      return artist == null || artist.isEmpty ? q.title : '${q.title} — $artist';
    }
    return '';
  }

  void _fillCurrentSong() {
    final label = _currentSongLabel();
    if (label.isEmpty) {
      _toast('现在没有正在播放的歌，也可以手动写歌名～');
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _songCtrl.text = label);
    _toast('已带上当前这首歌');
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final loaded = <_SoundPlace>[];
    for (final s in raw) {
      try {
        loaded.add(_SoundPlace.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
    loaded.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (!mounted) return;
    setState(() {
      _notes
        ..clear()
        ..addAll(loaded);
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      _notes.map((n) => jsonEncode(n.toJson())).toList(),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 3)),
    );
  }

  Future<void> _add() async {
    final song = _songCtrl.text.trim();
    final place = _placeCtrl.text.trim();
    if (song.isEmpty || place.isEmpty) {
      _toast('写下歌名和地点，才算一个声音坐标～');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _notes.insert(
        0,
        _SoundPlace(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          song: song,
          place: place,
          mood: _moodCtrl.text.trim(),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
    await _save();
    _placeCtrl.clear();
    _moodCtrl.clear();
    _toast('这个声音坐标收好了。');
  }

  Future<void> _delete(_SoundPlace note) async {
    HapticFeedback.selectionClick();
    setState(() => _notes.remove(note));
    await _save();
    _toast('这个坐标删掉了');
  }

  @override
  Widget build(BuildContext context) {
    final places = <String, int>{};
    for (final n in _notes) {
      places[n.place] = (places[n.place] ?? 0) + 1;
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('耳机里的地点'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              24 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.94),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text('🎧', style: TextStyle(fontSize: 20)),
                          SizedBox(width: 8),
                          Text(
                            '给这一刻标个坐标',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _songCtrl,
                        decoration: InputDecoration(
                          hintText: '正在听的歌',
                          prefixIcon: const Icon(Icons.music_note, size: 16),
                          suffixIcon: IconButton(
                            tooltip: '带上当前播放',
                            icon: const Icon(Icons.play_circle_outline, size: 18),
                            color: AppColors.blue,
                            onPressed: _fillCurrentSong,
                          ),
                          isDense: true,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _placeCtrl,
                        decoration: const InputDecoration(
                          hintText: '在哪里听的？比如：回家的公交上',
                          prefixIcon: Icon(Icons.place_outlined, size: 16),
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _moodCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: '这一句不用分析，写下来就好…',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _add,
                          icon: const Icon(Icons.add_location_alt_outlined, size: 17),
                          label: const Text('收进声音地图'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text(
                      '我的声音地图',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navy,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${_notes.length} 个片段 · ${places.length} 个地点',
                      style: const TextStyle(
                        fontSize: 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (places.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final entry in places.entries)
                        Chip(
                          avatar: const Icon(Icons.place_outlined, size: 13),
                          label: Text('${entry.key} · ${entry.value}'),
                          labelStyle: const TextStyle(fontSize: 11),
                          visualDensity: VisualDensity.compact,
                          side: BorderSide.none,
                          backgroundColor: AppColors.mint.withOpacity(0.28),
                        ),
                    ],
                  ),
                const SizedBox(height: 10),
                if (_notes.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 34),
                    child: const Text(
                      '还没有声音坐标～\n下次戴耳机时记一个吧',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.8,
                      ),
                    ),
                  )
                else
                  for (final note in _notes)
                    _noteCard(note),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _noteCard(_SoundPlace note) {
    final date = DateTime.fromMillisecondsSinceEpoch(note.createdAt);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: AppColors.sky.withOpacity(0.18),
              borderRadius: BorderRadius.circular(11),
            ),
            child: const Icon(Icons.headphones, size: 17, color: AppColors.blue),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  note.song,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(Icons.place_outlined,
                        size: 12, color: AppColors.textSecondary),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        note.place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                if (note.mood.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    '“${note.mood}”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                ],
                const SizedBox(height: 6),
                Text(
                  '${date.month}/${date.day} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '删除这个坐标',
            icon: const Icon(Icons.close, size: 16),
            color: AppColors.textSecondary,
            onPressed: () => _delete(note),
          ),
        ],
      ),
    );
  }
}
