import 'dart:math';

import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

class _Card {
  final String name;
  final String symbol;
  final String upright;
  final String reversed;
  final String advice;

  const _Card(this.name, this.symbol, this.upright, this.reversed, this.advice);
}

/// 大阿尔卡纳 22 张：正逆位含义 + 小鲸鱼建议。
const _deck = [
  _Card('愚者', '🌱', '新的开始、自由、勇气', '冲动、犹豫不决', '大胆迈出第一步，不必等到万事俱备'),
  _Card('魔术师', '✨', '创造力、行动力、资源齐备', '分心、自我怀疑', '你已有的能力比你以为的多，专注用起来'),
  _Card('女祭司', '🌙', '直觉、内在智慧、静观', '忽视内心、秘密', '安静下来，听听心里那个小小的声音'),
  _Card('皇后', '🌸', '丰盛、滋养、被爱', '过度付出、停滞', '好好照顾自己，也会照顾好身边人'),
  _Card('皇帝', '🏛️', '秩序、稳定、掌控', '固执、压力过大', '给生活定个小规则，会更轻松'),
  _Card('教皇', '📿', '学习、指引、传统', '盲从、刻板', '向有经验的人请教一句就够了'),
  _Card('恋人', '💞', '联结、选择、心动', '犹豫、价值观冲突', '真诚表达，比猜测更有用'),
  _Card('战车', '🦄', '前进、意志、胜利', '急躁、方向不清', '认准方向，稳稳加速就好'),
  _Card('力量', '🦁', '温柔的坚定、耐心', '自我怀疑、急躁', '温柔不等于软弱，你比想象中强大'),
  _Card('隐者', '🏮', '独处、沉淀、内省', '孤立、逃避', '给自己留一段不被打扰的时间'),
  _Card('命运之轮', '🎡', '转机、循环、时机', '停滞、抗拒变化', '变化正在路上，顺流而行'),
  _Card('正义', '⚖️', '公平、理性、真相', '偏见、逃避责任', '把事实摆开，答案自然清楚'),
  _Card('倒吊人', '🙃', '换角度、暂停、领悟', '无谓牺牲、拖延', '换个角度看，坏事也许是好事'),
  _Card('死神', '🦋', '结束与重生、蜕变', '抗拒改变、留恋', '放下旧的，新的才有位置'),
  _Card('节制', '🫖', '平衡、耐心、融合', '失衡、极端', '别急，慢慢来比较快'),
  _Card('恶魔', '🪄', '欲望、执着、束缚', '挣脱、觉醒', '看看有什么在悄悄消耗你'),
  _Card('高塔', '🗼', '突破、真相、重建', '动荡、恐惧', '旧结构倒了，正好建更好的'),
  _Card('星星', '⭐', '希望、治愈、灵感', '失望、信心不足', '抬头看看，星光一直都在'),
  _Card('月亮', '🌕', '潜意识、迷雾、想象', '困惑、焦虑', '夜里想太多，白天会清楚些'),
  _Card('太阳', '☀️', '喜悦、活力、成功', '短暂低落、过度乐观', '今天适合晒晒太阳、见见喜欢的人'),
  _Card('审判', '📯', '觉醒、召唤、新阶段', '自我批评、迟疑', '你准备好了，回应内心的召唤'),
  _Card('世界', '🌍', '圆满、完成、新旅程', '收尾未竟、不满足', '为一个小成就认真开心一下'),
];

const _colors = ['天蓝', '薄荷绿', '奶油白', '蜜桃粉', '薰衣草紫', '阳光黄'];
const _tips = [
  '今天适合把一件小事做到底',
  '别忘了给自己留一点发呆时间',
  '主动问候一个人，会有暖心回应',
  '把想说的话写下来，心会轻很多',
  '听一首喜欢的歌，节奏会带你走',
  '早点休息，明天的你会感谢今天',
];

/// 每日塔罗运势：根据日期确定性抽牌（每天固定，不随刷新改变），
/// 支持单张指引 / 三张牌阵，点卡片翻牌看正逆位解读。
class TarotScreen extends StatefulWidget {
  const TarotScreen({super.key});

  @override
  State<TarotScreen> createState() => _TarotScreenState();
}

class _TarotScreenState extends State<TarotScreen> {
  int _spread = 1;
  late final List<int> _indices;
  late final List<bool> _reversed;
  late final List<bool> _flipped;
  late final int _score;
  late final int _luckyColor;
  late final int _luckyNumber;
  late final int _tip;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final seed = now.year * 10000 + now.month * 100 + now.day;
    final rnd = Random(seed);
    final count = 3;
    final all = List<int>.generate(_deck.length, (i) => i)..shuffle(rnd);
    _indices = all.sublist(0, count);
    _reversed = [for (var i = 0; i < count; i++) rnd.nextBool()];
    _flipped = [false, false, false];
    _score = 5 + rnd.nextInt(6);
    _luckyColor = rnd.nextInt(_colors.length);
    _luckyNumber = 1 + rnd.nextInt(99);
    _tip = rnd.nextInt(_tips.length);
  }

  void _switchSpread(int spread) {
    if (_spread == spread) return;
    setState(() {
      _spread = spread;
      for (var i = 0; i < _flipped.length; i++) {
        _flipped[i] = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return CuteBackground(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 30),
        child: Column(
          children: [
            const Text(
              '今日塔罗',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: AppColors.navy,
              ),
            ),
            Text(
              '${now.month}月${now.day}日 · 小鲸鱼为你抽的牌',
              style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            // 今日运势摘要。
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.88),
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: AppColors.divider),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('今日运势',
                          style: TextStyle(fontSize: 14, color: AppColors.textSecondary)),
                      Text(
                        '${'⭐' * (_score ~/ 2)}${_score.isOdd ? '✨' : ''} $_score/10',
                        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _info('幸运色', _colors[_luckyColor]),
                      _info('幸运数字', '$_luckyNumber'),
                      _info('鲸鱼贴士', null, icon: true),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _tips[_tip],
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.blue,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // 牌阵切换。
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppColors.divider),
              ),
              child: Row(
                children: [
                  for (var i = 0; i < 2; i++)
                    Expanded(
                      child: GestureDetector(
                        onTap: () => _switchSpread(i + 1),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          padding: const EdgeInsets.symmetric(vertical: 9),
                          decoration: BoxDecoration(
                            color: _spread == i + 1
                                ? AppColors.blue
                                : Colors.transparent,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Text(
                            i == 0 ? '单张指引' : '三张牌阵',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: _spread == i + 1
                                  ? Colors.white
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            // 卡牌区：固定高度容器，彻底避免切换牌阵时的布局抖动。
            SizedBox(
              height: _spread == 1 ? 280 : 190,
              child: _spread == 1
                  ? _card(0, width: 180, height: 280)
                  : Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var i = 0; i < 3; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          _card(i, width: 104, height: 190),
                        ],
                      ],
                    ),
            ),
            const SizedBox(height: 16),
            Text(
              _spread == 1 ? '轻点卡牌翻牌' : '从左到右：过去 · 现在 · 未来，轻点翻牌',
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _info(String label, String? value, {bool icon = false}) => Column(
        children: [
          Text(label,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
          const SizedBox(height: 3),
          icon
              ? const StaticCharacter(state: CharacterState.idle, size: 30)
              : Text(value!,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: AppColors.navy)),
        ],
      );

  Widget _card(int i, {required double width, required double height}) {
    final card = _deck[_indices[i]];
    final flipped = _flipped[i];
    final reversed = _reversed[i];
    final position = _spread == 3 ? ['过去', '现在', '未来'][i] : '今日指引';
    final big = _spread == 1;
    return RepaintBoundary(
      child: GestureDetector(
        onTap: () => setState(() => _flipped[i] = !flipped),
        child: Container(
          width: width,
          height: height,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            gradient: flipped
                ? const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFFF8EE), Color(0xFFE6F3FF)],
                  )
                : const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF6FB6E8), Color(0xFF9CD8F5)],
                  ),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: flipped ? AppColors.divider : AppColors.blue,
              width: 2,
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x334E90D6),
                blurRadius: 12,
                offset: Offset(0, 6),
              ),
            ],
          ),
          // 卡背与卡面叠放，只切换透明度：容器尺寸恒定 → 无双卡重叠、无布局抖动。
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 卡背（始终存在）
              Opacity(
                opacity: flipped ? 0.0 : 1.0,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    StaticCharacter(
                        state: CharacterState.bubble, size: big ? 64 : 44),
                    const SizedBox(height: 6),
                    const Text(
                      '✦ ✧ ✦',
                      style: TextStyle(color: Colors.white, fontSize: 13),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      position,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              // 卡面（始终存在）
              IgnorePointer(
                ignoring: !flipped,
                child: AnimatedOpacity(
                  opacity: flipped ? 1.0 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(reversed ? '🔄' : card.symbol,
                          style: TextStyle(fontSize: big ? 42 : 28)),
                      const SizedBox(height: 4),
                      Text(
                        card.name,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: big ? 18 : 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.navy,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        reversed ? '逆位' : '正位',
                        style: const TextStyle(
                          fontSize: 10,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        reversed ? card.reversed : card.upright,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: big ? 12 : 10,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (big) ...[
                        const SizedBox(height: 6),
                        const Divider(height: 1, color: AppColors.divider),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const StaticCharacter(
                                state: CharacterState.bubble, size: 24),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                card.advice,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.blue,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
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
