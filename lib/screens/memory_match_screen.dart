import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

class _Card {
  final int pairId;
  final String emoji;
  bool flipped;
  bool matched;

  _Card({required this.pairId, required this.emoji})
      : flipped = false,
        matched = false;
}

/// 记忆翻牌：8 对小动物，翻开配对，纯放松小游戏，无排行榜、无社交。
class MemoryMatchScreen extends StatefulWidget {
  const MemoryMatchScreen({super.key});

  @override
  State<MemoryMatchScreen> createState() => _MemoryMatchScreenState();
}

class _MemoryMatchScreenState extends State<MemoryMatchScreen> {
  static const _emojis = [
    '🐳', '🐧', '🐻', '🐱', '🐶', '🐰', '🦊', '🐼',
  ];

  final _rand = math.Random();
  List<_Card> _cards = [];
  int? _firstIndex;
  bool _busy = false;
  int _steps = 0;
  int _matchedPairs = 0;
  Timer? _timer;
  int _seconds = 0;
  bool _won = false;

  @override
  void initState() {
    super.initState();
    _startGame();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startGame() {
    _timer?.cancel();
    final deck = <_Card>[];
    for (var i = 0; i < _emojis.length; i++) {
      deck.add(_Card(pairId: i, emoji: _emojis[i]));
      deck.add(_Card(pairId: i, emoji: _emojis[i]));
    }
    deck.shuffle(_rand);
    setState(() {
      _cards = deck;
      _firstIndex = null;
      _busy = false;
      _steps = 0;
      _matchedPairs = 0;
      _seconds = 0;
      _won = false;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && !_won) setState(() => _seconds++);
    });
  }

  void _flip(int index) {
    final card = _cards[index];
    if (_busy || card.flipped || card.matched || _won) return;

    setState(() => card.flipped = true);

    if (_firstIndex == null) {
      _firstIndex = index;
      return;
    }

    final first = _cards[_firstIndex!];
    _steps++;
    _busy = true;

    if (first.pairId == card.pairId) {
      Future.delayed(const Duration(milliseconds: 320), () {
        if (!mounted) return;
        setState(() {
          first.matched = true;
          card.matched = true;
          _firstIndex = null;
          _busy = false;
          _matchedPairs++;
          if (_matchedPairs == _emojis.length) {
            _won = true;
            _timer?.cancel();
          }
        });
        if (_matchedPairs == _emojis.length) _showWin();
      });
    } else {
      Future.delayed(const Duration(milliseconds: 720), () {
        if (!mounted) return;
        setState(() {
          first.flipped = false;
          card.flipped = false;
          _firstIndex = null;
          _busy = false;
        });
      });
    }
  }

  void _showWin() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
        title: const Text('全部找到啦！', textAlign: TextAlign.center),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('🐳', style: TextStyle(fontSize: 56)),
            const SizedBox(height: 8),
            Text('用了 $_steps 步 · ${_fmt(_seconds)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _startGame();
            },
            child: const Text('再来一局'),
          ),
        ],
      ),
    );
  }

  String _fmt(int s) {
    final m = (s ~/ 60).toString().padLeft(2, '0');
    final sec = (s % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('记忆翻牌'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.restart_alt),
            onPressed: _startGame,
            tooltip: '重新开始',
          ),
        ],
      ),
      body: CuteBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _statChip(Icons.stairs_outlined, '$_steps 步'),
                  const SizedBox(width: 12),
                  _statChip(Icons.schedule, _fmt(_seconds)),
                  const SizedBox(width: 12),
                  _statChip(Icons.check_circle_outline, '$_matchedPairs/8'),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                '翻开两张一样的，把它们都找出来～',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 18),
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = 4.0;
                  final spacing = 10.0;
                  final width = (constraints.maxWidth - spacing * (cols - 1)) / cols;
                  return GridView.count(
                    crossAxisCount: 4,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    mainAxisSpacing: spacing,
                    crossAxisSpacing: spacing,
                    childAspectRatio: 0.82,
                    children: [
                      for (var i = 0; i < _cards.length; i++)
                        _cardWidget(_cards[i], i, width),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statChip(IconData icon, String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: AppColors.blue),
          const SizedBox(width: 5),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.navy,
            ),
          ),
        ],
      ),
    );
  }

  Widget _cardWidget(_Card card, int index, double width) {
    final showFace = card.flipped || card.matched;
    return GestureDetector(
      onTap: () => _flip(index),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: Curves.easeOut,
        child: SizedBox(
          key: ValueKey(showFace),
          width: width,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: width / 0.82,
            decoration: BoxDecoration(
              color: card.matched
                  ? AppColors.mint.withOpacity(0.45)
                  : showFace
                      ? Colors.white
                      : AppColors.blue,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: card.matched ? AppColors.mint : AppColors.divider,
                width: card.matched ? 2 : 1,
              ),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A4E90D6),
                  blurRadius: 8,
                  offset: Offset(0, 3),
                ),
              ],
            ),
            alignment: Alignment.center,
            child: showFace
                ? Text(card.emoji, style: const TextStyle(fontSize: 34))
                : const Icon(Icons.bubble_chart, color: Colors.white70, size: 34),
          ),
        ),
      ),
    );
  }
}
