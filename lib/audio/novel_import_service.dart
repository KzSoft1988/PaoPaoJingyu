import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import '../data/models/novel.dart';

/// 导入结果：书名、作者、编码、正文、识别出的章节。
class ImportedNovel {
  final String title;
  final String? author;
  final String encoding;
  final String text;
  final List<Chapter> chapters;
  final String savedPath; // 解码后的 UTF-8 正文文件（App 私有目录）

  const ImportedNovel({
    required this.title,
    this.author,
    required this.encoding,
    required this.text,
    required this.chapters,
    required this.savedPath,
  });
}

/// 本地小说导入：选文件 → 复制私有目录 → 原生智能解码(GBK/GB18030/UTF-8)
/// → 正则自动分章。
class NovelImportService {
  static const _channel = MethodChannel('com.bubblewhale.app/novel');
  static const _uuid = Uuid();

  /// 弹出文件选择器，支持一次导入多本。用户取消返回空列表。
  Future<List<ImportedNovel>> pickAndImport() async {
    final picked = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['txt', 'text'],
    );
    if (picked.isEmpty) return const [];

    final dir = await getApplicationDocumentsDirectory();
    final novelsDir = Directory(p.join(dir.path, 'novels'));
    if (!await novelsDir.exists()) await novelsDir.create(recursive: true);

    final out = <ImportedNovel>[];
    for (final file in picked) {
      try {
        final id = _uuid.v4();
        final rawPath = p.join(novelsDir.path, '${id}_raw.txt');
        final decodedPath = p.join(novelsDir.path, '$id.txt');

        // file_picker 13 在 Android 返回 content:// URI，用字节流复制进私有目录。
        final raw = File(rawPath);
        final sink = raw.openWrite();
        await for (final chunk in file.readAsByteStream()) {
          sink.add(chunk);
        }
        await sink.flush();
        await sink.close();

        // 交给原生按 BOM / 严格 UTF-8 / GB18030 解码后写入 UTF-8 文件。
        String encoding;
        try {
          encoding = await _channel.invokeMethod<String>('decodeNovel', {
                'src': rawPath,
                'dst': decodedPath,
              }) ?? 'UTF-8';
        } on PlatformException {
          // 原生解码失败时兜底：按 UTF-8 容错读取。
          encoding = 'UTF-8 (兼容)';
          await File(decodedPath).writeAsString(
            await raw.readAsString(),
          );
        }

        // 清理原始字节文件，避免重复占用空间。
        try { await raw.delete(); } catch (_) {}

        final decodedFile = File(decodedPath);
        if (!await decodedFile.exists()) continue;
        var text = await decodedFile.readAsString();
        if (text.trim().isEmpty) continue;

        final meta = parseTitleAuthor(file.name);
        final chapters = detectChapters(text);
        out.add(ImportedNovel(
          title: meta.title,
          author: meta.author,
          encoding: encoding,
          text: text,
          chapters: chapters,
          savedPath: decodedPath,
        ));
      } catch (_) {
        // 单本失败不影响其余文件。
        continue;
      }
    }
    return out;
  }

  /// 从文件名解析书名与作者。
  /// 支持 "书名 作者.txt"、"书名_作者.txt"、"书名-by-作者.txt"。
  static ({String title, String? author}) parseTitleAuthor(String fileName) {
    var name = fileName;
    // 去扩展名
    final dot = name.lastIndexOf('.');
    if (dot > 0) name = name.substring(0, dot);
    name = name.trim();

    // 常见分隔符：空格、下划线、短横线、"by"
    final seps = [RegExp(r'\s+by\s+', caseSensitive: false), RegExp(r'[-—_]'), RegExp(r'\s{2,}')];
    for (final sep in seps) {
      final parts = name.split(sep);
      if (parts.length >= 2) {
        final title = parts.first.trim();
        final author = parts.sublist(1).join(' ').trim();
        if (title.isNotEmpty && author.isNotEmpty && author.length <= 20) {
          return (title: title, author: author);
        }
      }
    }
    return (title: name.isEmpty ? '未命名小说' : name, author: null);
  }

  /// 自动分章：识别常见中文/英文章节标题行，返回带字符偏移的章节列表。
  /// 若未识别到任何章节，则生成单一章节"正文"。
  static List<Chapter> detectChapters(String text) {
    final patterns = <RegExp>[
      // 第X章 / 第X回 / 第X节 / 第X部 / 第X卷（中文或阿拉伯数字）
      RegExp(r'^\s*第\s*[0-9零〇一二三四五六七八九十百千万两]+\s*[章回节部卷篇集].{0,40}$'),
      // 序章 / 楔子 / 尾声 / 番外 / 后记 / 前言
      RegExp(r'^\s*(序章|序言|楔子|尾声|番外|后记|前言|引子|结局|终章).{0,30}$'),
      // Chapter 1 / CHAPTER ONE 等
      RegExp(r'^\s*[cC]hapter\s+[0-9IVXLCDM一二三四五六七八九十]+.{0,40}$'),
      // 纯数字编号行：1. / 1、 / 001 （要求较短，避免误伤正文）
      RegExp(r'^\s*[0-9]{1,4}\s*[.．、].{0,40}$'),
    ];

    final novelId = 'pending'; // insert 时会被替换为真实 id
    final detected = <({int offset, String title})>[];
    var offset = 0;
    final lines = text.split('\n');
    for (final line in lines) {
      final trimmed = line.trim();
      // 标题行不宜过长，避免把正文整段误判为章节
      // 含句末标点的多半是正文句子而非章节标题（如"第二章内容……"），排除。
      final looksLikeSentence =
          RegExp(r'[。！？!?；;…]').hasMatch(trimmed);
      if (trimmed.isNotEmpty && trimmed.length <= 42 && !looksLikeSentence) {
        for (final pattern in patterns) {
          if (pattern.hasMatch(trimmed)) {
            detected.add((offset: offset, title: trimmed));
            break;
          }
        }
      }
      offset += line.length + 1; // +1 为被 split 掉的 '\n'
    }

    // 正文开头若在前 200 字内且有内容但无章节标题，补一个"开头"章节，
    // 避免开篇文字不属于任何章节。
    final chapters = <Chapter>[];
    if (detected.isEmpty) {
      chapters.add(Chapter(
        id: _uuid.v4(),
        novelId: novelId,
        title: '正文',
        startOffset: 0,
        sortOrder: 0,
      ));
      return chapters;
    }

    if (detected.first.offset > 0) {
      chapters.add(Chapter(
        id: _uuid.v4(),
        novelId: novelId,
        title: '开头',
        startOffset: 0,
        sortOrder: 0,
      ));
    }
    for (var i = 0; i < detected.length; i++) {
      chapters.add(Chapter(
        id: _uuid.v4(),
        novelId: novelId,
        title: detected[i].title,
        startOffset: detected[i].offset,
        sortOrder: chapters.length,
      ));
    }
    return chapters;
  }

  /// 用真实 novelId 替换临时章节的归属（导入时调用）。
  static List<Chapter> bindChapters(List<Chapter> chapters, String novelId) =>
      chapters.map((c) => Chapter(
            id: c.id,
            novelId: novelId,
            title: c.title,
            startOffset: c.startOffset,
            sortOrder: c.sortOrder,
          )).toList();
}
