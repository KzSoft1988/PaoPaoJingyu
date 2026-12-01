import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 一次照料记录：时间 + 动作 + 备注。
class _CareLog {
  final int id;
  final int petId;
  final String action;
  final String note;
  final DateTime at;

  _CareLog({
    required this.id,
    required this.petId,
    required this.action,
    required this.note,
    required this.at,
  });

  String encode() =>
      '$id|$petId|$action|${note.replaceAll('|', '／')}|${at.millisecondsSinceEpoch}';

  static _CareLog? decode(String raw) {
    final parts = raw.split('|');
    if (parts.length < 5) return null;
    final id = int.tryParse(parts[0]);
    final petId = int.tryParse(parts[1]);
    final at = int.tryParse(parts[4]);
    if (id == null || petId == null || at == null) return null;
    return _CareLog(
      id: id,
      petId: petId,
      action: parts[2],
      note: parts[3].replaceAll('／', '|'),
      at: DateTime.fromMillisecondsSinceEpoch(at),
    );
  }
}

/// 一个小伙伴（绿植或宠物）。
class _Buddy {
  final int id;
  final String name;
  final String emoji;
  final String kind; // 'plant' / 'pet'

  _Buddy({required this.id, required this.name, required this.emoji, required this.kind});

  String encode() => '$id|$kind|$emoji|${name.replaceAll('|', '／')}';

  static _Buddy? decode(String raw) {
    final parts = raw.split('|');
    if (parts.length < 4) return null;
    final id = int.tryParse(parts[0]);
    if (id == null) return null;
    return _Buddy(
      id: id,
      kind: parts[1],
      emoji: parts[2],
      name: parts[3].replaceAll('／', '|'),
    );
  }
}

/// 绿植/宠物照料日记：浇水喂食打卡 + 日常小记，数据只存本机。
class CareJournalScreen extends StatefulWidget {
  const CareJournalScreen({super.key});

  @override
  State<CareJournalScreen> createState() => _CareJournalScreenState();
}

class _CareJournalScreenState extends State<CareJournalScreen> {
  static const _keyBuddies = 'care_buddies_v1';
  static const _keyLogs = 'care_logs_v1';
  static const _plantActions = ['浇水', '晒太阳', '施肥', '修剪'];
  static const _petActions = ['喂食', '铲屎', '陪玩', '洗澡'];

  final _nameCtrl = TextEditingController();
  String _newKind = 'plant';
  List<_Buddy> _buddies = [];
  List<_CareLog> _logs = [];
  int? _selectedId;
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    _buddies = (prefs.getStringList(_keyBuddies) ?? [])
        .map(_Buddy.decode)
        .whereType<_Buddy>()
        .toList();
    _logs = (prefs.getStringList(_keyLogs) ?? [])
        .map(_CareLog.decode)
        .whereType<_CareLog>()
        .toList();
    _logs.sort((a, b) => b.at.compareTo(a.at));
    _selectedId ??= _buddies.isNotEmpty ? _buddies.first.id : null;
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _saveBuddies() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyBuddies, _buddies.map((b) => b.encode()).toList());
  }

  Future<void> _saveLogs() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyLogs, _logs.map((l) => l.encode()).toList());
  }

  _Buddy? get _selected {
    if (_buddies.isEmpty) return null;
    return _buddies.where((b) => b.id == _selectedId).firstOrNull ?? _buddies.first;
  }

  void _addBuddy() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('给它起个名字吧～')),
      );
      return;
    }
    final buddy = _Buddy(
      id: DateTime.now().microsecondsSinceEpoch,
      name: name,
      emoji: _newKind == 'plant' ? '🌱' : '🐾',
      kind: _newKind,
    );
    setState(() {
      _buddies.add(buddy);
      _selectedId = buddy.id;
      _nameCtrl.clear();
    });
    _saveBuddies();
  }

  void _deleteBuddy(_Buddy buddy) {
    setState(() {
      _buddies.remove(buddy);
      _logs.removeWhere((l) => l.petId == buddy.id);
      if (_selectedId == buddy.id) {
        _selectedId = _buddies.isNotEmpty ? _buddies.first.id : null;
      }
    });
    _saveBuddies();
    _saveLogs();
  }

  Future<void> _doCare(String action) async {
    final buddy = _selected;
    if (buddy == null) return;
    final noteCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('${buddy.emoji} 给「${buddy.name}」${action}'),
        content: TextField(
          controller: noteCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            hintText: '记一句（可不填）…',
            border: UnderlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('记下来'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() {
      _logs.insert(
        0,
        _CareLog(
          id: DateTime.now().microsecondsSinceEpoch,
          petId: buddy.id,
          action: action,
          note: noteCtrl.text.trim(),
          at: DateTime.now(),
        ),
      );
    });
    await _saveLogs();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('${buddy.name} 的「$action」记好啦～'),
          duration: const Duration(seconds: 2),
        ),
      );
    }
  }

  String _fmtDate(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(t.year, t.month, t.day);
    final diff = today.difference(day).inDays;
    final time = '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
    if (diff == 0) return '今天 $time';
    if (diff == 1) return '昨天 $time';
    return '${t.month}月${t.day}日 $time';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('照料日记'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: AppColors.divider),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.eco, size: 18, color: AppColors.mint),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '照顾一个小生命，也是照顾自己的心情',
                        style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              const Text('我的小伙伴',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.navy)),
              const SizedBox(height: 10),
              _buddiesRow(),
              const SizedBox(height: 12),
              _addBuddyCard(),
              const SizedBox(height: 20),
              if (_selected != null) ...[
                Text('给「${_selected!.name}」打卡',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.navy)),
                const SizedBox(height: 10),
                _actionsRow(),
                const SizedBox(height: 20),
                Text('照料记录',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold, color: AppColors.navy)),
                const SizedBox(height: 10),
                _logsList(),
              ] else
                Container(
                  padding: const EdgeInsets.all(24),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.85),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: const Text(
                    '🌱\n先在上面添加一个绿植或宠物吧',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppColors.textSecondary, height: 1.8),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buddiesRow() {
    if (!_loaded) {
      return const Center(child: CircularProgressIndicator(color: AppColors.blue));
    }
    if (_buddies.isEmpty) {
      return Text('还没有小伙伴，添加一个吧～',
          style: TextStyle(fontSize: 12, color: AppColors.textSecondary));
    }
    return SizedBox(
      height: 60,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _buddies.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final b = _buddies[i];
          final selected = b.id == _selectedId;
          return GestureDetector(
            onTap: () => setState(() => _selectedId = b.id),
            onLongPress: () => _deleteBuddy(b),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? AppColors.blue.withOpacity(0.15) : Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: selected ? AppColors.blue : AppColors.divider,
                  width: selected ? 2 : 1,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(b.emoji, style: const TextStyle(fontSize: 22)),
                  const SizedBox(width: 6),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(b.name,
                          style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: selected ? AppColors.blue : AppColors.navy)),
                      Text(b.kind == 'plant' ? '绿植' : '宠物',
                          style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _addBuddyCard() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          Row(
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'plant', label: Text('🌱 绿植')),
                  ButtonSegment(value: 'pet', label: Text('🐾 宠物')),
                ],
                selected: {_newKind},
                onSelectionChanged: (v) => setState(() => _newKind = v.first),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _nameCtrl,
                  onSubmitted: (_) => _addBuddy(),
                  decoration: InputDecoration(
                    hintText: '名字，比如「小绿」「团子」',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    filled: true,
                    fillColor: const Color(0xFFF5FAFF),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                icon: const Icon(Icons.add_circle, color: AppColors.blue, size: 30),
                onPressed: _addBuddy,
                tooltip: '添加',
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('长按小伙伴可删除',
              style: TextStyle(fontSize: 10, color: AppColors.textSecondary.withOpacity(0.7))),
        ],
      ),
    );
  }

  Widget _actionsRow() {
    final isPlant = _selected!.kind == 'plant';
    final actions = isPlant ? _plantActions : _petActions;
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final action in actions)
          ActionChip(
            avatar: Icon(
              isPlant ? Icons.water_drop_outlined : Icons.restaurant_outlined,
              size: 16,
              color: AppColors.blue,
            ),
            label: Text(action, style: const TextStyle(fontSize: 13)),
            onPressed: () => _doCare(action),
            backgroundColor: Colors.white.withOpacity(0.92),
            side: const BorderSide(color: AppColors.divider),
          ),
      ],
    );
  }

  Widget _logsList() {
    final buddyLogs = _logs.where((l) => l.petId == _selected!.id).toList();
    if (buddyLogs.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.85),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.divider),
        ),
        child: Text('还没有记录，点上面的按钮打第一次卡吧～',
            style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
      );
    }
    return Column(
      children: [
        for (final log in buddyLogs.take(30))
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.divider),
            ),
            child: Row(
              children: [
                Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: AppColors.mint.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(_selected!.emoji, style: const TextStyle(fontSize: 18)),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(log.action,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.navy)),
                      if (log.note.isNotEmpty)
                        Text(log.note,
                            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                    ],
                  ),
                ),
                Text(_fmtDate(log.at),
                    style: const TextStyle(fontSize: 10, color: AppColors.textSecondary)),
              ],
            ),
          ),
      ],
    );
  }
}
