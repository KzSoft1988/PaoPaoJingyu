import 'package:flutter/material.dart';
import '../core/constants.dart';

/// 一行带时间戳的歌词。
class LyricLine {
  final Duration time;
  final String text;

  const LyricLine({required this.time, required this.text});
}

/// 解析 LRC 时间戳行 `[mm:ss.xx]歌词`，也兼容纯文本（按行、无时间轴）。
List<LyricLine> parseLyrics(String raw) {
  final lines = <LyricLine>[];
  final lrc = RegExp(r'\[(\d{1,2}):(\d{2})(?:[.:](\d{1,3}))?\]');
  for (final rawLine in raw.split(RegExp(r'\r?\n'))) {
    final line = rawLine.trim();
    if (line.isEmpty) continue;
    final matches = lrc.allMatches(line).toList();
    if (matches.isEmpty) {
      // 纯文本兜底：不参与高亮，按固定顺序展示。
      lines.add(LyricLine(time: Duration.zero, text: line));
      continue;
    }
    final text = line.replaceAll(lrc, '').trim();
    if (text.isEmpty) continue;
    for (final m in matches) {
      final min = int.tryParse(m.group(1) ?? '0') ?? 0;
      final sec = int.tryParse(m.group(2) ?? '0') ?? 0;
      final fracRaw = m.group(3) ?? '0';
      final frac = (int.tryParse(fracRaw) ?? 0) /
          (fracRaw.length >= 3 ? 1000 : (fracRaw.length == 2 ? 100 : 10));
      final time = Duration(
        milliseconds: ((min * 60 + sec + frac) * 1000).round(),
      );
      lines.add(LyricLine(time: time, text: text));
    }
  }
  lines.sort((a, b) => a.time.compareTo(b.time));
  return lines;
}

/// 歌词列表：按播放进度高亮当前行并自动滚动。
class LyricsView extends StatefulWidget {
  final String raw;
  final ValueNotifier<Duration> position;
  final bool hasLyrics;

  const LyricsView({
    super.key,
    required this.raw,
    required this.position,
    required this.hasLyrics,
  });

  @override
  State<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends State<LyricsView> {
  late final List<LyricLine> _lines;
  final _scroll = ScrollController();
  int _active = -1;

  @override
  void initState() {
    super.initState();
    _lines = parseLyrics(widget.raw);
    widget.position.addListener(_onPosition);
    _onPosition();
  }

  @override
  void didUpdateWidget(covariant LyricsView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.raw != widget.raw) {
      _lines
        ..clear()
        ..addAll(parseLyrics(widget.raw));
      _active = -1;
      _onPosition();
    }
  }

  @override
  void dispose() {
    widget.position.removeListener(_onPosition);
    _scroll.dispose();
    super.dispose();
  }

  void _onPosition() {
    if (_lines.isEmpty) return;
    final pos = widget.position.value;
    var idx = 0;
    for (var i = 0; i < _lines.length; i++) {
      if (_lines[i].time <= pos) {
        idx = i;
      } else {
        break;
      }
    }
    if (idx == _active) return;
    if (!mounted) return;
    setState(() => _active = idx);
    // 自动滚到当前行附近，避免歌词多时看不到高亮。
    if (_scroll.hasClients) {
      _scroll.animateTo(
        (_active * 34.0).clamp(0.0, _scroll.position.maxScrollExtent),
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.hasLyrics || _lines.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 26, horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.72),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.divider),
        ),
        child: const Column(
          children: [
            Icon(Icons.lyrics_outlined, size: 36, color: AppColors.sky),
            SizedBox(height: 8),
            Text(
              '没有歌词信息',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: AppColors.navy,
              ),
            ),
            SizedBox(height: 4),
            Text(
              '这首歌没有关联歌词文件，点下方按钮导入 .lrc 试试～',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
          ],
        ),
      );
    }

    return Container(
      height: 168,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.72),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: ListView.builder(
        controller: _scroll,
        padding: const EdgeInsets.symmetric(vertical: 60),
        itemCount: _lines.length,
        itemBuilder: (context, i) {
          final active = i == _active;
          return AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 34,
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: BoxDecoration(
              color: active ? AppColors.sky.withOpacity(0.18) : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              _lines[i].text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: active ? 15 : 13,
                fontWeight: active ? FontWeight.bold : FontWeight.normal,
                color: active ? AppColors.blue : AppColors.textSecondary,
              ),
            ),
          );
        },
      ),
    );
  }
}
