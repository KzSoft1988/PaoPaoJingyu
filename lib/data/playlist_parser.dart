import 'dart:io';
import 'dart:typed_data';
import 'package:clipboard_image_picker/clipboard_image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:uuid/uuid.dart';
import 'models/playlist_item.dart';

/// 歌单文本解析：制表符 → 带空格短横线 → 整行歌名兜底。
class PlaylistParser {
  static final _uuid = const Uuid();

  /// 返回 (歌名, 歌手) 候选列表。
  static List<({String title, String? artist})> parse(String text) {
    final result = <({String title, String? artist})>[];
    for (final rawLine in text.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      // 1) 制表符：左侧歌名，右侧歌手（多数音乐 App 导出格式）
      if (line.contains('\t')) {
        final parts = line.split('\t').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        if (parts.length >= 2) {
          result.add((title: parts[0], artist: parts[1]));
          continue;
        }
      }

      // 2) 带空格短横线：判断方向
      final dash = RegExp(r'\s+[-–—]\s+');
      if (dash.hasMatch(line)) {
        final parts = line.split(dash).map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        if (parts.length >= 2) {
          final a = parts[0];
          final b = parts[1];
          final dir = _detectDirection(a, b);
          result.add(dir == Direction.artistFirst
              ? (title: b, artist: a)
              : (title: a, artist: b));
          continue;
        }
      }

      // 3) 整行歌名兜底
      result.add((title: line, artist: null));
    }
    return result;
  }

  static Direction _detectDirection(String a, String b) {
    // 轻量启发式：含常见歌手后缀/长度明显更像歌手的一侧作为歌手。
    final artistHints = ['乐队', '乐团', '组合', '合唱团', '乐团', 'band', 'the '];
    final aLower = a.toLowerCase();
    final bLower = b.toLowerCase();
    if (artistHints.any((h) => aLower.contains(h))) return Direction.artistFirst;
    if (artistHints.any((h) => bLower.contains(h))) return Direction.titleFirst;
    // 普遍格式是「歌名 - 歌手」，故默认左侧歌名。
    if (a.length > b.length * 2) return Direction.artistFirst;
    return Direction.titleFirst;
  }

  static List<PlaylistItem> toItems(List<({String title, String? artist})> candidates,
      {String mood = '随便听听'}) {
    return candidates
        .where((c) => c.title.isNotEmpty)
        .map((c) => PlaylistItem(
              id: _uuid.v4(),
              title: c.title,
              artist: c.artist,
              mood: mood,
              createdAt: DateTime.now(),
            ))
        .toList();
  }
}

enum Direction { titleFirst, artistFirst }

/// 截图 OCR：相册 + 剪贴板双通道，ML Kit 中文识别。
class ScreenshotOcr {
  final TextRecognizer _recognizer = TextRecognizer(script: TextRecognitionScript.chinese);

  Future<List<String>> recognizeFromClipboard() async {
    final bytes = await ClipboardImagePicker.getClipboardImage();
    if (bytes == null || bytes.isEmpty) return [];
    final tempDir = await getTemporaryDirectory();
    final file = File('${tempDir.path}/bubble_ocr_${DateTime.now().millisecondsSinceEpoch}.jpg');
    await file.writeAsBytes(bytes);
    try {
      return await recognizeFromPath(file.path);
    } finally {
      if (await file.exists()) await file.delete();
    }
  }

  Future<Uint8List?> clipboardBytes() => ClipboardImagePicker.getClipboardImage();

  Future<List<String>> recognizeFromPath(String path) async {
    final input = InputImage.fromFilePath(path);
    final result = await _recognizer.processImage(input);
    return result.blocks
        .expand((b) => b.lines)
        .map((l) => l.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();
  }

  void close() => _recognizer.close();
}
