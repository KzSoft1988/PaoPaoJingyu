import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 一条暗号词条：一个符号代表一句只有自己懂的含义
class _CodeEntry {
  final String id;
  final String symbol;
  final String meaning;
  _CodeEntry({required this.id, required this.symbol, required this.meaning});

  Map<String, dynamic> toJson() =>
      {'id': id, 'symbol': symbol, 'meaning': meaning};
  factory _CodeEntry.fromJson(Map<String, dynamic> j) => _CodeEntry(
        id: j['id'] as String,
        symbol: j['symbol'] as String,
        meaning: j['meaning'] as String,
      );
}

/// 一条用符号写下的秘密
class _SecretNote {
  final String id;
  final String cipher; // 由符号拼成的密文
  final String plain; // 自己的明文备注（只有展开才看）
  final int createdAt;
  _SecretNote({
    required this.id,
    required this.cipher,
    required this.plain,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'cipher': cipher,
        'plain': plain,
        'createdAt': createdAt,
      };
  factory _SecretNote.fromJson(Map<String, dynamic> j) => _SecretNote(
        id: j['id'] as String,
        cipher: j['cipher'] as String,
        plain: j['plain'] as String,
        createdAt: j['createdAt'] as int,
      );
}

/// 秘密暗号本：自定义符号与含义，用符号写秘密，别人翻到也看不懂。
class SecretCodeScreen extends StatefulWidget {
  const SecretCodeScreen({super.key});

  @override
  State<SecretCodeScreen> createState() => _SecretCodeScreenState();
}

class _SecretCodeScreenState extends State<SecretCodeScreen> {
  static const _kDict = 'secret_code_dict';
  static const _kNotes = 'secret_code_notes';
  static const _symbolPool = <String>[
    '🌙', '⭐', '🫧', '🐳', '🍃', '🌧️', '☀️', '🎐',
    '🕯️', '🧸', '💌', '🔮', '🍬', '🎵', '🪵', '🦋',
  ];

  final _symbolCtrl = TextEditingController();
  final _meaningCtrl = TextEditingController();
  final _plainCtrl = TextEditingController();
  final List<_CodeEntry> _dict = [];
  final List<_SecretNote> _notes = [];
  final List<_CodeEntry> _draft = [];
  int _tab = 0;
  bool _revealed = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _symbolCtrl.dispose();
    _meaningCtrl.dispose();
    _plainCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final dictRaw = prefs.getStringList(_kDict) ?? [];
    final notesRaw = prefs.getStringList(_kNotes) ?? [];
    setState(() {
      _dict.clear();
      _dict.addAll(dictRaw
          .map((s) => _CodeEntry.fromJson(jsonDecode(s) as Map<String, dynamic>)));
      _notes.clear();
      _notes.addAll(notesRaw
          .map((s) => _SecretNote.fromJson(jsonDecode(s) as Map<String, dynamic>)));
      _notes.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    });
  }

  Future<void> _saveDict() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        _kDict, _dict.map((e) => jsonEncode(e.toJson())).toList());
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
        _kNotes, _notes.map((e) => jsonEncode(e.toJson())).toList());
  }

  String _newId() => DateTime.now().microsecondsSinceEpoch.toString();

  void _addEntry() {
    final symbol = _symbolCtrl.text.trim();
    final meaning = _meaningCtrl.text.trim();
    if (symbol.isEmpty || meaning.isEmpty) {
      _toast('符号和含义都要填哦');
      return;
    }
    setState(() {
      _dict.add(_CodeEntry(id: _newId(), symbol: symbol, meaning: meaning));
      _symbolCtrl.clear();
      _meaningCtrl.clear();
    });
    _saveDict();
    _toast('记住啦：$symbol = $meaning');
  }

  void _deleteEntry(_CodeEntry e) {
    setState(() => _dict.remove(e));
    _saveDict();
  }

  void _pickSymbol(String s) {
    setState(() => _symbolCtrl.text = s);
    HapticFeedback.selectionClick();
  }

  void _addToDraft(_CodeEntry e) {
    setState(() => _draft.add(e));
    HapticFeedback.lightImpact();
  }

  void _saveNote() {
    if (_draft.isEmpty) {
      _toast('先选几个符号组成秘密');
      return;
    }
    final cipher = _draft.map((e) => e.symbol).join(' ');
    final note = _SecretNote(
      id: _newId(),
      cipher: cipher,
      plain: _plainCtrl.text.trim(),
      createdAt: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() {
      _notes.insert(0, note);
      _draft.clear();
      _plainCtrl.clear();
      _revealed = false;
      _tab = 1;
    });
    _saveNotes();
    _toast('封存好啦，别人只看到一串符号');
  }

  void _deleteNote(_SecretNote n) {
    setState(() => _notes.remove(n));
    _saveNotes();
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), behavior: SnackBarBehavior.floating),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('秘密暗号本'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 6),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.92),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.divider),
                ),
                child: const Row(
                  children: [
                    Text('🔐', style: TextStyle(fontSize: 22)),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '先编好符号的含义，再用符号写下只有自己懂的秘密',
                        style: TextStyle(fontSize: 12, color: AppColors.navy),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // 两个页签
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.85),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    Expanded(child: _tabBtn(0, '暗号词典（${_dict.length}）')),
                    Expanded(child: _tabBtn(1, '我的秘密（${_notes.length}）')),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _tab == 0 ? _dictView() : _notesView(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tabBtn(int index, String label) {
    final active = _tab == index;
    return GestureDetector(
      onTap: () => setState(() => _tab = index),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 9),
        decoration: BoxDecoration(
          color: active ? AppColors.blue : Colors.transparent,
          borderRadius: BorderRadius.circular(11),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            fontWeight: active ? FontWeight.bold : FontWeight.normal,
            color: active ? Colors.white : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  /// 词典页：新建词条 + 常用符号
  Widget _dictView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.94),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('新暗号',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy)),
              const SizedBox(height: 10),
              const Text('挑一个符号',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final s in _symbolPool)
                    GestureDetector(
                      onTap: () => _pickSymbol(s),
                      child: Container(
                        width: 36,
                        height: 36,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _symbolCtrl.text == s
                              ? AppColors.sky.withOpacity(0.35)
                              : const Color(0xFFF5FAFF),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _symbolCtrl.text == s
                                ? AppColors.blue
                                : AppColors.divider,
                          ),
                        ),
                        child: Text(s, style: const TextStyle(fontSize: 18)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  SizedBox(
                    width: 60,
                    child: TextField(
                      controller: _symbolCtrl,
                      textAlign: TextAlign.center,
                      decoration: const InputDecoration(
                        hintText: '符号',
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _meaningCtrl,
                      decoration: const InputDecoration(
                        hintText: '它代表什么？（如：今天想你了）',
                        isDense: true,
                        contentPadding:
                            EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _addEntry,
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('记住这个暗号'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_dict.isEmpty)
          _empty('还没有暗号，先编一个吧～')
        else
          for (final e in _dict)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF5FAFF),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(e.symbol, style: const TextStyle(fontSize: 20)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      e.meaning,
                      style: const TextStyle(fontSize: 13, color: AppColors.navy),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        size: 18, color: AppColors.textSecondary),
                    onPressed: () => _deleteEntry(e),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  /// 秘密页：写秘密（拼符号）+ 封存的秘密列表
  Widget _notesView() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 30),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.94),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.divider),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('写一句秘密',
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy)),
              const SizedBox(height: 8),
              if (_dict.isEmpty)
                const Text('先去「暗号词典」编几个符号吧',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.textSecondary))
              else
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in _dict)
                      GestureDetector(
                        onTap: () => _addToDraft(e),
                        child: Tooltip(
                          message: e.meaning,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.sky.withOpacity(0.18),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.sky),
                            ),
                            child: Text(e.symbol,
                                style: const TextStyle(fontSize: 18)),
                          ),
                        ),
                      ),
                  ],
                ),
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8F5FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.divider),
                ),
                child: _draft.isEmpty
                    ? const Text('点上面的符号，拼成一句话…',
                        style: TextStyle(
                            fontSize: 13, color: AppColors.textSecondary))
                    : Text(
                        _draft.map((e) => e.symbol).join(' '),
                        style: const TextStyle(
                            fontSize: 22, letterSpacing: 4, color: AppColors.navy),
                      ),
              ),
              if (_draft.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: () => setState(() => _draft.clear()),
                      child: const Text('清空', style: TextStyle(fontSize: 12)),
                    ),
                  ),
                ),
              const SizedBox(height: 4),
              TextField(
                controller: _plainCtrl,
                decoration: const InputDecoration(
                  hintText: '给自己看的一句话（可不填）',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _saveNote,
                  icon: const Icon(Icons.lock_outline, size: 16),
                  label: const Text('封存秘密'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        if (_notes.isEmpty)
          _empty('还没有秘密，写下一个吧～')
        else
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text('已封存',
                  style: TextStyle(fontSize: 13, color: AppColors.textSecondary)),
              TextButton.icon(
                onPressed: () => setState(() => _revealed = !_revealed),
                icon: Icon(
                    _revealed ? Icons.visibility_off : Icons.visibility,
                    size: 15),
                label: Text(_revealed ? '隐藏明文' : '显示明文',
                    style: const TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(foregroundColor: AppColors.blue),
              ),
            ],
          ),
        for (final n in _notes)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.9),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.divider),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(n.cipher,
                    style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: 4,
                        color: AppColors.navy)),
                if (_revealed && n.plain.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text('→ ${n.plain}',
                      style: const TextStyle(
                          fontSize: 13, color: AppColors.textSecondary)),
                ],
                const SizedBox(height: 6),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _fmt(n.createdAt),
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textSecondary),
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_outline,
                          size: 18, color: AppColors.textSecondary),
                      onPressed: () => _deleteNote(n),
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _empty(String text) => Container(
        padding: const EdgeInsets.symmetric(vertical: 40),
        alignment: Alignment.center,
        child: Text(text,
            style: const TextStyle(fontSize: 13, color: AppColors.textSecondary)),
      );

  String _fmt(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.month}月${d.day}日 ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }
}
