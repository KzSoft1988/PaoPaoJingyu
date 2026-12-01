import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../data/models/novel.dart';
import '../data/repositories/novel_repository.dart';
import '../audio/novel_import_service.dart';

/// 章节管理：查看/重命名/删除章节标记，手动在当前偏移添加标记，或重新自动识别。
/// 章节仅存标题与起始偏移，正文仍从原文按偏移截取。
class ChapterManageScreen extends StatefulWidget {
  final Novel novel;
  final String text;
  const ChapterManageScreen({super.key, required this.novel, required this.text});

  @override
  State<ChapterManageScreen> createState() => _ChapterManageScreenState();
}

class _ChapterManageScreenState extends State<ChapterManageScreen> {
  late final NovelRepository _repo;
  late List<Chapter> _chapters;
  late Novel _novel;

  @override
  void initState() {
    super.initState();
    _repo = NovelRepository(context.read<AppDatabase>());
    _novel = widget.novel;
    _chapters = [];
    _load();
  }

  Future<void> _load() async {
    final chapters = await _repo.chapters(_novel.id);
    final fresh = await _repo.get(_novel.id);
    if (!mounted) return;
    setState(() {
      _chapters = chapters;
      if (fresh != null) _novel = fresh;
    });
  }

  Future<void> _reDetect() async {
    final confirmed = await _confirm('重新识别章节', '将按标题规则重新分章，覆盖当前的章节标记（不影响正文和阅读进度）。');
    if (confirmed != true || !mounted) return;
    final detected = NovelImportService.detectChapters(widget.text);
    final bound = NovelImportService.bindChapters(detected, _novel.id);
    await _repo.replaceChapters(_novel.id, bound);
    await _load();
    if (mounted) _toast('已识别到 ${bound.length} 个章节');
  }

  Future<void> _addChapter() async {
    final ctrl = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('添加章节标记'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('在当前阅读位置插入一个章节标记：',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
            const SizedBox(height: 8),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: '章节标题',
                hintText: '例如：第四章 重逢',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('添加'),
          ),
        ],
      ),
    );
    if (result == null) return;
    await _repo.addChapter(_novel.id, result, _novel.lastOffset);
    await _load();
    if (mounted) _toast('章节已添加');
  }

  Future<void> _rename(Chapter chapter) async {
    final ctrl = TextEditingController(text: chapter.title);
    final result = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('重命名章节'),
        content: TextField(controller: ctrl, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, ctrl.text),
            child: const Text('保存'),
          ),
        ],
      ),
    );
    if (result == null || result.trim().isEmpty) return;
    await _repo.renameChapter(chapter.id, result.trim());
    await _load();
  }

  Future<void> _delete(Chapter chapter) async {
    final confirmed = await _confirm('删除章节标记', '只删除这个章节标记，正文内容不受影响。');
    if (confirmed != true) return;
    await _repo.deleteChapter(_novel.id, chapter.id);
    await _load();
  }

  Future<bool?> _confirm(String title, String message) => showDialog<bool>(
        context: context,
        builder: (_) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('确定'),
            ),
          ],
        ),
      );

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('章节管理'),
        actions: [
          IconButton(
            icon: const Icon(Icons.auto_fix_high_outlined),
            tooltip: '重新识别章节',
            onPressed: _reDetect,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.blue,
        onPressed: _addChapter,
        icon: const Icon(Icons.add),
        label: const Text('添加标记'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '《${_novel.title}》共 ${_chapters.length} 章 · 已读 ${_novel.progressPercent}%\n'
                '点重命名可修改标题，点删除只移除标记、不动正文。',
                style: const TextStyle(fontSize: 13, color: AppColors.navy, height: 1.5),
              ),
            ),
          ),
          Expanded(
            child: _chapters.isEmpty
                ? const Center(
                    child: Text('还没有章节标记，点右下角添加或右上角识别',
                        style: TextStyle(color: AppColors.textSecondary)))
                : ListView.separated(
                    itemCount: _chapters.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (_, i) {
                      final c = _chapters[i];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.divider,
                          child: Text('${i + 1}',
                              style: const TextStyle(fontSize: 12, color: AppColors.navy)),
                        ),
                        title: Text(c.title, style: const TextStyle(fontSize: 14)),
                        subtitle: Text('起始位置：第 ${c.startOffset} 字',
                            style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 20),
                              tooltip: '重命名',
                              onPressed: () => _rename(c),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              tooltip: '删除标记',
                              onPressed: () => _delete(c),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
