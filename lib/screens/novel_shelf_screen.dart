import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../audio/novel_import_service.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../data/models/novel.dart';
import '../data/repositories/novel_repository.dart';
import '../widgets/cute_background.dart';
import 'reader_screen.dart';

/// 小说书架：导入本地 TXT（智能解码 GBK/UTF-8）、搜索过滤、删除、继续阅读。
class NovelShelfScreen extends StatefulWidget {
  const NovelShelfScreen({super.key});

  @override
  State<NovelShelfScreen> createState() => _NovelShelfScreenState();
}

class _NovelShelfScreenState extends State<NovelShelfScreen> {
  late final NovelRepository _repo;
  final _searchCtrl = TextEditingController();
  List<Novel> _novels = [];
  bool _importing = false;

  @override
  void initState() {
    super.initState();
    _repo = NovelRepository(context.read<AppDatabase>());
    _load();
    _searchCtrl.addListener(_load);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final novels = await _repo.list(keyword: _searchCtrl.text);
    if (!mounted) return;
    setState(() => _novels = novels);
  }

  Future<void> _import() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final service = NovelImportService();
      final imported = await service.pickAndImport();
      if (imported.isEmpty) {
        if (mounted) _toast('没有选择文件，或文件无法读取');
      } else {
        for (final item in imported) {
          // 先插入占位拿到 id，再用真实 id 绑定章节归属。
          final novel = await _repo.insert(
            title: item.title,
            author: item.author,
            filePath: item.savedPath,
            totalChars: item.text.length,
            encoding: item.encoding,
            chapters: const [],
          );
          final bound = NovelImportService.bindChapters(item.chapters, novel.id);
          await _repo.replaceChapters(novel.id, bound);
        }
        if (mounted) _toast('成功导入 ${imported.length} 本小说');
      }
    } catch (e) {
      if (mounted) _toast('导入失败：$e');
    } finally {
      if (mounted) setState(() => _importing = false);
      await _load();
    }
  }

  Future<void> _openReader(Novel novel) async {
    // 打开前刷新一次进度（DB 中的最新值）
    final fresh = await _repo.get(novel.id) ?? novel;
    if (!mounted) return;
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ReaderScreen(novel: fresh),
    ));
    // 返回书架后刷新进度显示
    _load();
  }

  Future<void> _delete(Novel novel) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('删除小说'),
        content: Text('确定要从书架移除《${novel.title}》吗？\n正文文件与阅读进度会一并删除，无法恢复。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    // 删除数据库记录与本地解码文件
    try {
      final file = File(novel.filePath);
      if (await file.exists()) await file.delete();
    } catch (_) {}
    await _repo.delete(novel.id);
    await _load();
    if (mounted) _toast('已删除《${novel.title}》');
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('小说书架'),
        actions: [
          IconButton(
            icon: const Icon(Icons.library_add_outlined),
            tooltip: '导入本地小说',
            onPressed: _import,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.blue,
        onPressed: _import,
        icon: _importing
            ? const SizedBox(
                width: 16, height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.add),
        label: Text(_importing ? '导入中…' : '导入小说'),
      ),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: TextField(
                controller: _searchCtrl,
                decoration: InputDecoration(
                  hintText: '搜索书名或作者',
                  prefixIcon: const Icon(Icons.search, color: AppColors.blue),
                  suffixIcon: _searchCtrl.text.isNotEmpty
                      ? IconButton(
                          icon: const Icon(Icons.close, color: AppColors.textSecondary),
                          onPressed: () => _searchCtrl.clear(),
                        )
                      : null,
                  contentPadding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
            ),
            Expanded(
              child: _novels.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.auto_stories_outlined, size: 56, color: AppColors.sky),
                          const SizedBox(height: 12),
                          Text(
                            _searchCtrl.text.isNotEmpty
                                ? '没搜到《${_searchCtrl.text}》'
                                : '书架空空的～\n点右下角导入本地 TXT 小说',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                color: AppColors.textSecondary, height: 1.5),
                          ),
                        ],
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 90),
                      itemCount: _novels.length,
                      itemBuilder: (_, i) => _novelCard(_novels[i]),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _novelCard(Novel novel) {
    final colors = [
      const Color(0xFF7EC4F0),
      const Color(0xFFA0E2D3),
      const Color(0xFFFFB6C1),
      const Color(0xFFFFDA82),
    ];
    final coverColor = colors[novel.title.hashCode.abs() % colors.length];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openReader(novel),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              // 书名首字作为封面
              Container(
                width: 62,
                height: 82,
                decoration: BoxDecoration(
                  color: coverColor,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(color: Color(0x22000000), blurRadius: 6, offset: Offset(2, 3)),
                  ],
                ),
                alignment: Alignment.center,
                child: Text(
                  novel.title.isNotEmpty ? novel.title[0] : '书',
                  style: const TextStyle(
                      fontSize: 30, fontWeight: FontWeight.bold, color: Colors.white),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      novel.title,
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold, color: AppColors.textPrimary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      novel.author ?? '未知作者',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: LinearProgressIndicator(
                            value: novel.progressPercent / 100,
                            backgroundColor: AppColors.divider,
                            color: AppColors.blue,
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${novel.progressPercent}%',
                            style: const TextStyle(fontSize: 12, color: AppColors.blue)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '${novel.chapterCount} 章 · ${novel.encoding ?? 'UTF-8'} · 已读至第 ${novel.lastOffset} 字',
                      style: const TextStyle(fontSize: 10, color: AppColors.textSecondary),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              IconButton(
                icon: const Icon(Icons.more_vert, color: AppColors.textSecondary),
                tooltip: '更多',
                onPressed: () => _showMenu(novel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMenu(Novel novel) {
    showModalBottomSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.play_arrow, color: AppColors.blue),
              title: Text(novel.lastOffset > 0 ? '继续阅读（${novel.progressPercent}%）' : '开始阅读'),
              onTap: () {
                Navigator.pop(context);
                _openReader(novel);
              },
            ),
            ListTile(
              leading: const Icon(Icons.restart_alt, color: AppColors.mint),
              title: const Text('从头开始阅读'),
              onTap: () async {
                Navigator.pop(context);
                final fresh = await _repo.get(novel.id) ?? novel;
                final reset = fresh.copyWith(lastOffset: 0);
                await _repo.updateNovel(reset);
                _openReader(reset);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline, color: Colors.redAccent),
              title: const Text('删除小说'),
              onTap: () {
                Navigator.pop(context);
                _delete(novel);
              },
            ),
          ],
        ),
      ),
    );
  }
}
