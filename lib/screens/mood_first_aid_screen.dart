import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';

/// 一组可真正照做的缓解小动作，点开卡片即可展开步骤。
class _Aid {
  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final List<String> steps;

  const _Aid({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.steps,
  });
}

/// 情绪急救箱：预设「难受时可以做的事」，一键展开照着做，无需登录、无社交。
class MoodFirstAidScreen extends StatefulWidget {
  const MoodFirstAidScreen({super.key});

  @override
  State<MoodFirstAidScreen> createState() => _MoodFirstAidScreenState();
}

class _MoodFirstAidScreenState extends State<MoodFirstAidScreen> {
  int? _expanded;

  static const _aids = <_Aid>[
    _Aid(
      emoji: '🌬️',
      title: '4-7-8 呼吸',
      subtitle: '吸气 4 秒 · 屏息 7 秒 · 呼气 8 秒',
      color: Color(0xFFDFF3FF),
      steps: [
        '找一个舒服的姿势坐好，肩膀放松。',
        '用鼻子轻轻吸气，心里数 4 下。',
        '屏住呼吸，数 7 下，不用憋到难受。',
        '用嘴巴慢慢呼气，数 8 下，把气吐干净。',
        '重复 4 轮，感受心跳慢慢平静。',
      ],
    ),
    _Aid(
      emoji: '🎧',
      title: '听一首喜欢的歌',
      subtitle: '把注意力交给旋律 3 分钟',
      color: Color(0xFFF0E6FF),
      steps: [
        '打开心情歌单，随便点一首现在想听的。',
        '戴上耳机，把音量调到舒服的大小。',
        '什么都不做，只听，跟着哼也可以。',
        '听完一首就好，允许自己慢慢缓过来。',
      ],
    ),
    _Aid(
      emoji: '🚿',
      title: '洗个热水澡',
      subtitle: '用温热的水冲走紧绷',
      color: Color(0xFFFFE9D6),
      steps: [
        '调好水温，先把手脚冲热。',
        '让水顺着肩膀流下来，感受放松。',
        '脑子里冒出来的念头，让它随水冲走。',
        '擦干身体，穿宽松的衣服，喝一口温水。',
      ],
    ),
    _Aid(
      emoji: '🚶',
      title: '出门走一走',
      subtitle: '换个环境，呼吸一下外面的空气',
      color: Color(0xFFE3F7E9),
      steps: [
        '穿上鞋，不带目的地出门。',
        '慢慢走，注意脚踩在地上的感觉。',
        '看看路边的树、天空和路过的人。',
        '走 10 分钟就够，回家后会有不一样的心情。',
      ],
    ),
    _Aid(
      emoji: '✍️',
      title: '把烦恼写下来',
      subtitle: '倒出来，就没那么重了',
      color: Color(0xFFFFF0D6),
      steps: [
        '打开备忘，新建一条，不用管格式。',
        '把脑子里所有难受的事都写下来。',
        '写完读一遍，划掉其中自己能改变的部分。',
        '合上本子，告诉自己：今天先到这里。',
      ],
    ),
    _Aid(
      emoji: '🧸',
      title: '抱抱自己',
      subtitle: '给自己一点温柔的安抚',
      color: Color(0xFFFFE3EC),
      steps: [
        '双手交叉抱住肩膀，轻轻拍一拍手臂。',
        '对自己说一句：辛苦了，你已经很好了。',
        '看看小鲸鱼，它一直在这里陪你。',
        '深呼吸三次，然后把肩膀放下来。',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('情绪急救箱'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 30),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: AppColors.divider),
                ),
                child: Row(
                  children: [
                    const StaticCharacter(state: CharacterState.happy, size: 64),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '难受的时候，照着做就好',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            '不用想太多，挑一个点开，一步一步来。',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              for (var i = 0; i < _aids.length; i++) _aidCard(_aids[i], i),
            ],
          ),
        ),
      ),
    );
  }

  Widget _aidCard(_Aid aid, int index) {
    final expanded = _expanded == index;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.divider),
      ),
      child: Column(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => setState(() => _expanded = expanded ? null : index),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: aid.color,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(aid.emoji, style: const TextStyle(fontSize: 22)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          aid.title,
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: AppColors.navy,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          aid.subtitle,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    expanded ? Icons.expand_less : Icons.expand_more,
                    color: AppColors.blue,
                  ),
                ],
              ),
            ),
          ),
          AnimatedCrossFade(
            duration: const Duration(milliseconds: 220),
            firstChild: const SizedBox(width: double.infinity, height: 0),
            secondChild: Padding(
              padding: const EdgeInsets.fromLTRB(18, 0, 18, 16),
              child: Column(
                children: [
                  const Divider(color: AppColors.divider, height: 1),
                  const SizedBox(height: 10),
                  for (var s = 0; s < aid.steps.length; s++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 20,
                            height: 20,
                            alignment: Alignment.center,
                            decoration: const BoxDecoration(
                              color: AppColors.sky,
                              shape: BoxShape.circle,
                            ),
                            child: Text(
                              '${s + 1}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              aid.steps[s],
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                                height: 1.5,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            crossFadeState:
                expanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          ),
        ],
      ),
    );
  }
}
