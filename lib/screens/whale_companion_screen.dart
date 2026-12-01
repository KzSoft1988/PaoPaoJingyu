import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

import '../ai/companion_memory.dart';
import '../ai/deepseek_service.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

class _Chat {
  final String text;
  final bool isUser;
  _Chat(this.text, this.isUser);
}

/// 小鲸鱼悄悄话：接 DeepSeek，以陪伴/私密伙伴身份对话。
/// 每轮对话压缩成 ≤50 字记忆存本地 SQLite（时间/地点/事件/情感提示），下次对话注入上下文。
class WhaleCompanionScreen extends StatefulWidget {
  const WhaleCompanionScreen({super.key});

  @override
  State<WhaleCompanionScreen> createState() => _WhaleCompanionScreenState();
}

class _WhaleCompanionScreenState extends State<WhaleCompanionScreen> {
  final _ctrl = TextEditingController();
  final _scroll = ScrollController();
  final List<_Chat> _chats = [
    _Chat('嗨，我是小鲸鱼～这里是只属于我们的角落。今天想跟我说什么？', false),
  ];
  late CompanionMemoryStore _memory;
  late DeepSeekService _ai;
  bool _busy = false;
  bool _hasKey = false;
  String _place = '家里';
  List<CompanionMemory> _memories = [];
  static const _places = ['家里', '路上', '公司', '学校', '户外', '别处'];

  @override
  void initState() {
    super.initState();
    _memory = CompanionMemoryStore.of(context);
    _ai = context.read<DeepSeekService>();
    _load();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final hasKey = await _ai.hasKey();
    final enabled = await _ai.isEnabled();
    final mems = await _memory.recent();
    if (!mounted) return;
    setState(() {
      _hasKey = hasKey && enabled;
      _memories = mems;
    });
  }

  Future<void> _send() async {
    final text = _ctrl.text.trim();
    if (text.isEmpty || _busy) return;
    setState(() {
      _chats.add(_Chat(text, true));
      _busy = true;
      _ctrl.clear();
    });
    _scrollToBottom();

    final now = DateFormat('yyyy-MM-dd HH:mm').format(DateTime.now());
    final memLines = await _memory.contextLines();
    final reply = await _ai.chat(userText: text, memories: memLines, place: _place);
    if (!mounted) return;
    setState(() => _chats.add(_Chat(reply, false)));
    _scrollToBottom();

    // 压缩这一轮为记忆（时间/地点/事件/情感，≤50字）
    final compressed = await _ai.compressMemory(
      userText: text,
      reply: reply,
      now: now,
      place: _place,
    );
    await _memory.add(
      summary: compressed.summary,
      place: compressed.place,
      event: compressed.event,
      emotion: compressed.emotion,
    );
    await _load();
    if (!mounted) return;
    setState(() => _busy = false);
    _scrollToBottom();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _clearMemory() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('忘掉这些记忆？'),
        content: const Text('小鲸鱼会清空本地记住的所有小事，对话也会重新开始。此操作不可撤销。'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.pinkAccent),
            child: const Text('清空'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _memory.clear();
    if (!mounted) return;
    setState(() {
      _memories = [];
      _chats.clear();
      _chats.add(_Chat('好啦，我们重新认识一次吧～我是小鲸鱼 🫧', false));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('小鲸鱼悄悄话'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: '清空记忆',
            onPressed: _clearMemory,
          ),
        ],
      ),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            // 未配置 AI 提示
            if (!_hasKey)
              Container(
                margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF3E0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.info_outline, size: 18, color: Colors.orange),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '还没开启 AI，小鲸鱼会用本地温柔模板陪你。设置里填 DeepSeek Key 并开启后，就能记住你的事啦。',
                        style: TextStyle(fontSize: 12, color: AppColors.navy),
                      ),
                    ),
                  ],
                ),
              ),
            // 地点选择
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Row(
                children: [
                  const Icon(Icons.place_outlined, size: 16, color: AppColors.blue),
                  const SizedBox(width: 6),
                  const Text('现在在',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                  const SizedBox(width: 6),
                  DropdownButton<String>(
                    value: _place,
                    items: [
                      for (final p in _places)
                        DropdownMenuItem(value: p, child: Text(p, style: const TextStyle(fontSize: 13))),
                    ],
                    onChanged: (v) => setState(() => _place = v ?? _place),
                    underline: const SizedBox.shrink(),
                    style: const TextStyle(color: AppColors.navy, fontSize: 13),
                  ),
                  const Spacer(),
                  Text('${_memories.length} 条记忆',
                      style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                ],
              ),
            ),
            // 对话区
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                itemCount: _chats.length + (_busy ? 1 : 0),
                itemBuilder: (context, index) {
                  if (_busy && index == _chats.length) {
                    return const Padding(
                      padding: EdgeInsets.all(12),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          SizedBox(width: 8),
                          Text('小鲸鱼在想…',
                              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
                        ],
                      ),
                    );
                  }
                  final chat = _chats[index];
                  return _bubble(chat);
                },
              ),
            ),
            // 记忆速览
            if (_memories.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.8),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.memory_outlined, size: 14, color: AppColors.blue),
                        SizedBox(width: 4),
                        Text('最近记住的小事',
                            style: TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _memories.take(2).map((m) => '· ${m.summary}').join('\n'),
                      style: const TextStyle(fontSize: 11, color: AppColors.navy, height: 1.4),
                    ),
                  ],
                ),
              ),
            // 输入区
            Container(
              padding: EdgeInsets.fromLTRB(
                12, 8, 12, 8 + MediaQuery.viewPaddingOf(context).bottom),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _ctrl,
                      minLines: 1,
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: '跟小鲸鱼说点什么…',
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: const BorderSide(color: AppColors.divider),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                      ),
                      onSubmitted: (_) => _send(),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 46,
                    height: 46,
                    child: FilledButton(
                      onPressed: _busy ? null : _send,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.blue,
                        padding: EdgeInsets.zero,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Icon(Icons.send, size: 20),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bubble(_Chat chat) {
    if (chat.isUser) {
      return Align(
        alignment: Alignment.centerRight,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          decoration: BoxDecoration(
            color: AppColors.blue,
            borderRadius: BorderRadius.circular(16).copyWith(
              topRight: const Radius.circular(4),
            ),
          ),
          child: Text(chat.text,
              style: const TextStyle(fontSize: 14, color: Colors.white, height: 1.4)),
        ),
      );
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const StaticCharacter(state: CharacterState.idle, size: 44),
          const SizedBox(width: 4),
          Flexible(
            child: Container(
              margin: const EdgeInsets.symmetric(vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16).copyWith(
                  topLeft: const Radius.circular(4),
                ),
                border: Border.all(color: AppColors.divider),
              ),
              child: Text(chat.text,
                  style: const TextStyle(fontSize: 14, color: AppColors.navy, height: 1.4)),
            ),
          ),
        ],
      ),
    );
  }
}
