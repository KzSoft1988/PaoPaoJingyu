import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../widgets/static_character.dart';
import 'wishlist_screen.dart';
import 'mood_first_aid_screen.dart';
import 'bubble_pop_screen.dart';
import 'memory_match_screen.dart';
import 'decision_spinner_screen.dart';
import 'care_journal_screen.dart';
import 'secret_mailbox_screen.dart';
import 'gentle_reminders_screen.dart';
import 'voice_journal_screen.dart';
import 'sand_draw_screen.dart';
import 'whale_companion_screen.dart';
import 'secret_code_screen.dart';
import 'glass_beads_screen.dart';
import 'whale_repair_screen.dart';
import 'quiet_stare_screen.dart';
import 'silent_company_screen.dart';
import 'pocket_ticket_screen.dart';
import 'sound_place_screen.dart';

class _Entry {
  final String title;
  final String subtitle;
  final String emoji;
  final Color color;
  final Widget Function() page;

  const _Entry({
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.color,
    required this.page,
  });
}

/// 放松小屋：整页毛绒底图 + 通用图标卡片，收纳私人治愈系小工具。
class RelaxHubScreen extends StatelessWidget {
  const RelaxHubScreen({super.key});

  static const _entries = <_Entry>[
    _Entry(
      title: '心愿清单',
      subtitle: '想做的事，一件件完成',
      emoji: '💝',
      color: Color(0xFFFFE3EC),
      page: WishlistScreen.new,
    ),
    _Entry(
      title: '情绪急救箱',
      subtitle: '难受时照着做的小动作',
      emoji: '🧰',
      color: Color(0xFFE3F7E9),
      page: MoodFirstAidScreen.new,
    ),
    _Entry(
      title: '捏泡泡',
      subtitle: '点破泡泡，放空一下',
      emoji: '🫧',
      color: Color(0xFFD6ECFF),
      page: BubblePopScreen.new,
    ),
    _Entry(
      title: '记忆翻牌',
      subtitle: '翻出成对的小动物',
      emoji: '🃏',
      color: Color(0xFFFFF0C2),
      page: MemoryMatchScreen.new,
    ),
    _Entry(
      title: '决策转盘',
      subtitle: '纠结时转一转，交给小鲸鱼',
      emoji: '🎡',
      color: Color(0xFFEAD9FF),
      page: DecisionSpinnerScreen.new,
    ),
    _Entry(
      title: '照料日记',
      subtitle: '绿植宠物的浇水喂食打卡',
      emoji: '🌱',
      color: Color(0xFFE3F7E9),
      page: CareJournalScreen.new,
    ),
    _Entry(
      title: '小鲸鱼悄悄话',
      subtitle: '私密伙伴，记住你说过的小事',
      emoji: '🐳',
      color: Color(0xFFD6ECFF),
      page: WhaleCompanionScreen.new,
    ),
    _Entry(
      title: '树洞信箱',
      subtitle: '写封不用寄出的信',
      emoji: '💌',
      color: Color(0xFFFFE3EC),
      page: SecretMailboxScreen.new,
    ),
    _Entry(
      title: '温柔提醒',
      subtitle: '喝水起身休息，轻声提醒',
      emoji: '⏰',
      color: Color(0xFFFFF0C2),
      page: GentleRemindersScreen.new,
    ),
    _Entry(
      title: '睡前语音小结',
      subtitle: '录 30 秒，说今天的自己',
      emoji: '🎙️',
      color: Color(0xFFEAD9FF),
      page: VoiceJournalScreen.new,
    ),
    _Entry(
      title: '沙画解压',
      subtitle: '倒沙、推沙，堆一座沙丘',
      emoji: '🏖️',
      color: Color(0xFFF7EAD6),
      page: SandDrawScreen.new,
    ),
    _Entry(
      title: '秘密暗号本',
      subtitle: '编一套只有自己懂的符号',
      emoji: '🔐',
      color: Color(0xFFEAD9FF),
      page: SecretCodeScreen.new,
    ),
    _Entry(
      title: '情绪琉璃厂',
      subtitle: '把心事烧成琉璃珠串成手链',
      emoji: '🔮',
      color: Color(0xFFFFE3EC),
      page: GlassBeadsScreen.new,
    ),
    _Entry(
      title: '小鲸鱼修理铺',
      subtitle: '照顾它，其实是照顾自己',
      emoji: '🩹',
      color: Color(0xFFD6ECFF),
      page: WhaleRepairScreen.new,
    ),
    _Entry(
      title: '一起发呆',
      subtitle: '60 秒，什么都不用做',
      emoji: '🌊',
      color: Color(0xFFD6ECFF),
      page: QuietStareScreen.new,
    ),
    _Entry(
      title: '鲸鱼替你沉默',
      subtitle: '按住屏幕，它就在',
      emoji: '🤫',
      color: Color(0xFFE3F7E9),
      page: SilentCompanyScreen.new,
    ),
    _Entry(
      title: '口袋车票',
      subtitle: '一段路，一句心情',
      emoji: '🎫',
      color: Color(0xFFFFF0C2),
      page: PocketTicketScreen.new,
    ),
    _Entry(
      title: '耳机里的地点',
      subtitle: '把歌和地点收成地图',
      emoji: '🎧',
      color: Color(0xFFEAD9FF),
      page: SoundPlaceScreen.new,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('放松小屋'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: Stack(
        children: [
          // 整页毛绒底图：云朵 + 小山丘，中间留白放内容。
          Positioned.fill(
            child: Image.asset(
              'assets/images/fluffy_hub_bg.png',
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
            ),
          ),
          // 轻微提亮，保证文字与图标清晰。
          Positioned.fill(
            child: Container(color: Colors.white.withOpacity(0.28)),
          ),
          SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.88),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(color: Colors.white, width: 1.2),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x144E90D6),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      const StaticCharacter(state: CharacterState.happy, size: 72),
                      const SizedBox(width: 12),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '给自己留一点松弛的时间',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: AppColors.navy,
                              ),
                            ),
                            SizedBox(height: 5),
                            Text(
                              '数据只存本机，安安静静陪着你。',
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
                const SizedBox(height: 14),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  padding: EdgeInsets.zero,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                    childAspectRatio: 0.94,
                  ),
                  itemCount: _entries.length,
                  itemBuilder: (context, index) =>
                      _iconCard(context, _entries[index]),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 通用图标卡片：圆形图标区可容纳任意 emoji，不绑定具体房子造型。
  Widget _iconCard(BuildContext context, _Entry entry) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => entry.page()),
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.86),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: Colors.white, width: 1.2),
            boxShadow: const [
              BoxShadow(
                color: Color(0x144E90D6),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 68,
                height: 68,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: entry.color,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: entry.color.withOpacity(0.7),
                      blurRadius: 10,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Text(entry.emoji, style: const TextStyle(fontSize: 32)),
              ),
              const SizedBox(height: 12),
              Text(
                entry.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: AppColors.navy,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                entry.subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
