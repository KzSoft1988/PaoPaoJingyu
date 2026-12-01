import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

/// 鲸鱼替你沉默：按住屏幕，鲸鱼安静陪着；松开就结束，不记录、不分析。
class SilentCompanyScreen extends StatefulWidget {
  const SilentCompanyScreen({super.key});

  @override
  State<SilentCompanyScreen> createState() => _SilentCompanyScreenState();
}

class _SilentCompanyScreenState extends State<SilentCompanyScreen> {
  bool _holding = false;
  bool _justEnded = false;
  Timer? _endTimer;

  @override
  void dispose() {
    _endTimer?.cancel();
    super.dispose();
  }

  void _setHolding(bool value) {
    if (_holding == value) return;
    HapticFeedback.selectionClick();
    _endTimer?.cancel();
    setState(() {
      _holding = value;
      _justEnded = !value;
    });
    if (!value) {
      _endTimer = Timer(const Duration(milliseconds: 1400), () {
        if (!mounted) return;
        setState(() => _justEnded = false);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final hint = _holding
        ? '我在。'
        : (_justEnded ? '我听到了。' : '按住这里，什么都不用说。');

    return Scaffold(
      appBar: AppBar(
        title: const Text('鲸鱼替你沉默'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: SafeArea(
          top: false,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
                child: Text(
                  '想说又不想打字的时候，按住就好。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary.withOpacity(0.9),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: (_) => _setHolding(true),
                  onTapUp: (_) => _setHolding(false),
                  onTapCancel: () => _setHolding(false),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.center,
                        radius: 0.72,
                        colors: [
                          AppColors.mint.withOpacity(_holding ? 0.24 : 0.08),
                          Colors.transparent,
                        ],
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 420),
                          curve: Curves.easeOutBack,
                          width: _holding ? 188 : 162,
                          height: _holding ? 188 : 162,
                          child: const StaticCharacter(
                            state: CharacterState.waiting,
                            size: 162,
                          ),
                        ),
                        const SizedBox(height: 24),
                        AnimatedSwitcher(
                          duration: const Duration(milliseconds: 320),
                          child: Text(
                            hint,
                            key: ValueKey<String>(hint),
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: _holding ? 20 : 15,
                              fontWeight:
                                  _holding ? FontWeight.w600 : FontWeight.normal,
                              color: _holding
                                  ? AppColors.navy
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: 24,
                  right: 24,
                  bottom: 20 + MediaQuery.viewPaddingOf(context).bottom,
                ),
                child: Text(
                  '松开后，这句话就留在这里，不会存到任何地方。',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary.withOpacity(0.75),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
