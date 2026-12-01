import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../data/models/memo.dart';
import '../data/repositories/memo_repository.dart';
import '../widgets/cute_background.dart';
import '../widgets/voice_input_sheet.dart';

class MemoEditorScreen extends StatefulWidget {
  final Memo? memo;
  const MemoEditorScreen({super.key, this.memo});

  @override
  State<MemoEditorScreen> createState() => _MemoEditorScreenState();
}

class _MemoEditorScreenState extends State<MemoEditorScreen> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _contentCtrl;
  late String _category;
  DateTime? _remindAt;
  String? _repeat = 'once';

  @override
  void initState() {
    super.initState();
    final m = widget.memo;
    _titleCtrl = TextEditingController(text: m?.title ?? '');
    _contentCtrl = TextEditingController(text: m?.content ?? '');
    _category = m?.category ?? AppStrings.categories.first;
    _remindAt = m?.remindAt;
    _repeat = m?.repeatRule ?? 'once';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _contentCtrl.dispose();
    super.dispose();
  }

  Future<void> _voice(TextEditingController target, {String title = '语音输入'}) async {
    final text = await showVoiceInputSheet(context, title: title);
    if (text == null || text.isEmpty) return;
    final old = target.text.trim();
    target.text = old.isEmpty ? text : '$old\n$text';
    target.selection = TextSelection.fromPosition(TextPosition(offset: target.text.length));
  }

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _remindAt ?? DateTime.now().add(const Duration(hours: 1)),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_remindAt ?? DateTime.now()),
    );
    if (time == null) return;
    setState(() {
      _remindAt = DateTime(date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('标题不能为空')),
      );
      return;
    }
    final repo = MemoRepository(context.read<AppDatabase>());
    Memo saved;
    if (widget.memo == null) {
      saved = await repo.create(
        title: title,
        content: _contentCtrl.text.trim(),
        category: _category,
        remindAt: _remindAt,
        repeatRule: _repeat,
      );
    } else {
      saved = widget.memo!.copyWith(
        title: title,
        content: _contentCtrl.text.trim(),
        category: _category,
        remindAt: _remindAt,
        repeatRule: _repeat,
        clearReminder: _remindAt == null,
      );
      await repo.update(saved);
    }
    if (mounted) Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // 用不透明背景：键盘弹起/收起时不会露出底层黑边。
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(widget.memo == null ? '写一条备忘' : '编辑备忘'),
        actions: [
          IconButton(
            icon: const Icon(Icons.check),
            onPressed: _save,
            tooltip: '保存',
          ),
        ],
      ),
      body: CuteBackground(
        withBubbles: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md,
              AppSpacing.md + MediaQuery.viewInsetsOf(context).bottom,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - AppSpacing.md * 2),
              child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CuteCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 12, 16),
                child: Column(
                  children: [
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: '标题',
                        prefixIcon: const Icon(Icons.title, color: AppColors.blue),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.mic_none, color: AppColors.blue),
                          tooltip: '说出标题',
                          onPressed: () => _voice(_titleCtrl, title: '说出标题'),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: _contentCtrl,
                      maxLines: 6,
                      decoration: InputDecoration(
                        labelText: '内容',
                        alignLabelWithHint: true,
                        prefixIcon: const Icon(Icons.notes, color: AppColors.blue),
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.mic_none, color: AppColors.blue),
                          tooltip: '说出内容',
                          onPressed: () => _voice(_contentCtrl, title: '说出内容'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              CuteCard(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    DropdownButtonFormField<String>(
                      value: _category,
                      decoration: const InputDecoration(
                        labelText: '分类',
                        prefixIcon: Icon(Icons.category_outlined, color: AppColors.blue),
                      ),
                      items: [
                        for (final c in AppStrings.categories)
                          DropdownMenuItem(value: c, child: Text(c)),
                      ],
                      onChanged: (v) => setState(() => _category = v ?? _category),
                    ),
                    const SizedBox(height: 12),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.alarm, color: AppColors.blue),
                      title: Text(
                        _remindAt == null
                            ? '设置提醒'
                            : '${_remindAt!.month}月${_remindAt!.day}日 '
                                '${_remindAt!.hour.toString().padLeft(2, '0')}:'
                                '${_remindAt!.minute.toString().padLeft(2, '0')}',
                      ),
                      trailing: _remindAt == null
                          ? const Icon(Icons.chevron_right, color: AppColors.textSecondary)
                          : IconButton(
                              icon: const Icon(Icons.close),
                              onPressed: () => setState(() => _remindAt = null),
                            ),
                      onTap: _pickDateTime,
                    ),
                    if (_remindAt != null)
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'once', label: Text('一次')),
                          ButtonSegment(value: 'daily', label: Text('每日')),
                          ButtonSegment(value: 'weekly', label: Text('每周')),
                        ],
                        selected: {_repeat ?? 'once'},
                        onSelectionChanged: (v) => setState(() => _repeat = v.first),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _save,
                icon: const Icon(Icons.check),
                label: const Text('保存这条备忘'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.blue,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
      ),
    );
  }
}
