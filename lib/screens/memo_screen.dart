import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../ai/deepseek_service.dart';
import '../core/app_state.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../data/models/memo.dart';
import '../data/repositories/memo_repository.dart';
import '../notifications/notification_service.dart';
import '../widgets/cute_background.dart';
import '../widgets/voice_input_sheet.dart';
import 'memo_editor_screen.dart';

class MemoScreen extends StatefulWidget {
  const MemoScreen({super.key});

  @override
  State<MemoScreen> createState() => _MemoScreenState();
}

class _MemoScreenState extends State<MemoScreen> {
  late final MemoRepository _repo;
  final _searchCtrl = TextEditingController();
  String _category = '全部';
  List<Memo> _memos = [];
  List<String> _categories = [];

  @override
  void initState() {
    super.initState();
    _repo = MemoRepository(context.read<AppDatabase>());
    _load();
    _searchCtrl.addListener(_load);
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final memos = await _repo.list(keyword: _searchCtrl.text, category: _category);
    final categories = await _repo.categories();
    if (!mounted) return;
    setState(() {
      _memos = memos;
      _categories = categories;
    });
  }

  Future<void> _voiceSearch() async {
    final text = await showVoiceInputSheet(context, title: '说出要搜索的词');
    if (text != null && text.isNotEmpty) _searchCtrl.text = text;
  }

  /// 清除备忘：有筛选时只清当前结果，否则清空全部，均需二次确认。
  Future<void> _clearMemos() async {
    final hasFilter =
        _searchCtrl.text.trim().isNotEmpty || _category != '全部';
    final scope = _searchCtrl.text.trim().isNotEmpty
        ? '搜索「${_searchCtrl.text.trim()}」的结果'
        : (_category != '全部' ? '「$_category」分类下的备忘' : '全部备忘');
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('确认清除？'),
        content: Text('将删除$scope（${_memos.length} 条），此操作不可恢复。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    // 先取消被删备忘的提醒，避免残留通知。
    for (final memo in _memos) {
      if (memo.remindAt != null) {
        await NotificationService().cancel(memo.id.hashCode.abs() % 100000);
      }
    }
    final count = hasFilter
        ? await _repo.clearFiltered(
            keyword: _searchCtrl.text, category: _category)
        : await _repo.clearAll();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已清除 $count 条备忘')),
      );
    }
  }

  Future<void> _openEditor([Memo? memo]) async {
    final saved = await Navigator.of(context).push<Memo>(
      MaterialPageRoute(builder: (_) => MemoEditorScreen(memo: memo)),
    );
    if (saved == null) return;
    await _syncReminder(saved);
    await _load();
  }

  Future<void> _syncReminder(Memo memo) async {
    final notifier = NotificationService();
    final id = memo.id.hashCode.abs() % 100000;
    if (memo.remindAt == null) {
      await notifier.cancel(id);
      return;
    }
    final when = memo.remindAt!;
    if (memo.repeatRule == 'daily') {
      await notifier.scheduleDaily(
        id: id,
        title: AppStrings.appName,
        body: memo.title,
        time: TimeOfDay.fromDateTime(when),
      );
    } else if (memo.repeatRule == 'weekly') {
      await notifier.scheduleWeekly(
        id: id,
        title: AppStrings.appName,
        body: memo.title,
        time: TimeOfDay.fromDateTime(when),
        weekday: when.weekday,
      );
    } else {
      await notifier.scheduleOnce(
        id: id,
        title: AppStrings.appName,
        body: memo.title,
        when: when,
      );
    }
  }

  /// 演示泡泡：点击备忘 -> 吐泡泡（含 AI 增强 + 登录门禁）。
  Future<void> _bubble(Memo memo) async {
    final state = context.read<AppState>();
    final ai = context.read<DeepSeekService>();
    final enabled = state.authenticated && await ai.isEnabled();
    if (enabled) {
      final result = await ai.enhance('${memo.title}\n${memo.content}');
      state.showBubble(text: result.message, guess: result.guess);
    } else {
      state.showBubble(text: memo.title, guess: memo.content);
    }
    await _showBubbleDialog();
  }

  Future<void> _showBubbleDialog() async {
    final state = context.read<AppState>();
    await showDialog(
      context: context,
      barrierDismissible: true,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('🫧 小鲸鱼说'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.bubbleText),
            if (state.bubbleGuess.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                state.bubbleGuess,
                style: const TextStyle(color: AppColors.textSecondary, fontStyle: FontStyle.italic),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              state.clearBubble();
              Navigator.pop(context);
            },
            child: const Text('收好啦'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(Memo memo) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('删除这条备忘？'),
        content: Text(memo.title),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('删除')),
        ],
      ),
    );
    if (confirm != true) return;
    await NotificationService().cancel(memo.id.hashCode.abs() % 100000);
    await _repo.delete(memo.id);
    await _load();
  }

  /// 生成去重后的分类标签；长按自定义分类可删除（备忘迁回「随手记」）。
  List<Widget> _buildCategoryChips() {
    final seen = <String>{};
    final all = <String>['全部'];
    for (final c in [...AppStrings.categories, ..._categories]) {
      if (seen.add(c)) all.add(c);
    }
    return [
      for (final c in all)
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: GestureDetector(
            onLongPress: c == '全部' || AppStrings.categories.contains(c)
                ? null
                : () => _confirmDeleteCategory(c),
            child: ChoiceChip(
              label: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(c),
                  if (c != '全部' && !AppStrings.categories.contains(c))
                    const Padding(
                      padding: EdgeInsets.only(left: 2),
                      child: Icon(Icons.close, size: 13, color: AppColors.textSecondary),
                    ),
                ],
              ),
              selected: _category == c,
              selectedColor: AppColors.sky.withOpacity(0.45),
              onSelected: (_) => setState(() {
                _category = c;
                _load();
              }),
            ),
          ),
        ),
    ];
  }

  Future<void> _confirmDeleteCategory(String category) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('删除「$category」标签？'),
        content: const Text('该分类下的备忘会迁回「随手记」，不会丢失。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('删除'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.deleteCategory(category);
    if (_category == category) _category = '全部';
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已删除「$category」标签，备忘已迁回随手记')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('我的备忘')),
      floatingActionButton: FloatingActionButton(
        backgroundColor: AppColors.blue,
        onPressed: () => _openEditor(),
        child: const Icon(Icons.add),
      ),
      body: CuteBackground(
        withBubbles: true,
        backgroundCharacter: 'assets/images/login_character.png',
        characterOpacity: 0.30,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: CuteCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                child: TextField(
                  controller: _searchCtrl,
                  decoration: InputDecoration(
                    hintText: '搜索备忘… 也可以点话筒语音输入',
                    prefixIcon: const Icon(Icons.search, color: AppColors.blue),
                    suffixIcon: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (_searchCtrl.text.isNotEmpty)
                          IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            tooltip: '清空搜索',
                            onPressed: () => _searchCtrl.clear(),
                          ),
                        IconButton(
                          icon: const Icon(Icons.mic_none, color: AppColors.blue),
                          tooltip: '语音搜索',
                          onPressed: _voiceSearch,
                        ),
                      ],
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    fillColor: Colors.transparent,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        // 去重：默认分类与数据库中已用分类合并后只保留一份，避免重复标签。
                        children: _buildCategoryChips(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  IconButton(
                    icon: const Icon(Icons.delete_sweep_outlined,
                        color: Colors.redAccent, size: 22),
                    tooltip: '清除备忘',
                    onPressed: _memos.isEmpty ? null : _clearMemos,
                  ),
                ],
              ),
            ),
            Expanded(
              child: _memos.isEmpty
                  ? Center(
                      child: CuteCard(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Image.asset(
                              'assets/images/login_character.png',
                              width: 96,
                              height: 104,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _searchCtrl.text.trim().isNotEmpty ||
                                      _category != '全部'
                                  ? '没有匹配的备忘～\n换个关键词或分类试试'
                                  : '还没有备忘呀～\n点右下角 + 写一条吧',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                  color: AppColors.textSecondary),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: EdgeInsets.fromLTRB(
                        16, 12, 16, 88 + MediaQuery.viewPaddingOf(context).bottom),
                      itemCount: _memos.length,
                      itemBuilder: (context, i) {
                        final memo = _memos[i];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: CuteCard(
                            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                            child: ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: AppColors.sky.withOpacity(0.24),
                                child: const Icon(Icons.notes, color: AppColors.blue, size: 19),
                              ),
                              title: Text(memo.title,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold, color: AppColors.navy)),
                              subtitle: Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Text(
                                  memo.content,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12),
                                ),
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (memo.remindAt != null)
                                    const Icon(Icons.alarm, size: 18, color: AppColors.blue),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        size: 20, color: AppColors.textSecondary),
                                    onPressed: () => _delete(memo),
                                  ),
                                ],
                              ),
                              onTap: () => _bubble(memo),
                              onLongPress: () => _openEditor(memo),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
