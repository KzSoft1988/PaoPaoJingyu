import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

class _Ticket {
  final String id;
  final String from;
  final String to;
  final String note;
  final int createdAt;

  const _Ticket({
    required this.id,
    required this.from,
    required this.to,
    required this.note,
    required this.createdAt,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'from': from,
        'to': to,
        'note': note,
        'createdAt': createdAt,
      };

  factory _Ticket.fromJson(Map<String, dynamic> j) => _Ticket(
        id: j['id'] as String,
        from: j['from'] as String,
        to: j['to'] as String,
        note: (j['note'] as String?) ?? '',
        createdAt: j['createdAt'] as int,
      );
}

/// 口袋车票：写一段行程和一句心情，收进本地票夹。不导航、不联网、不上传。
class PocketTicketScreen extends StatefulWidget {
  const PocketTicketScreen({super.key});

  @override
  State<PocketTicketScreen> createState() => _PocketTicketScreenState();
}

class _PocketTicketScreenState extends State<PocketTicketScreen> {
  static const _key = 'pocket_tickets_v1';

  final _fromCtrl = TextEditingController();
  final _toCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final List<_Ticket> _tickets = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _fromCtrl.dispose();
    _toCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    final loaded = <_Ticket>[];
    for (final s in raw) {
      try {
        loaded.add(_Ticket.fromJson(jsonDecode(s) as Map<String, dynamic>));
      } catch (_) {}
    }
    loaded.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (!mounted) return;
    setState(() {
      _tickets
        ..clear()
        ..addAll(loaded);
    });
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      _key,
      _tickets.map((t) => jsonEncode(t.toJson())).toList(),
    );
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 3)),
    );
  }

  Future<void> _add() async {
    final from = _fromCtrl.text.trim();
    final to = _toCtrl.text.trim();
    if (from.isEmpty || to.isEmpty) {
      _toast('写上从哪里到哪里，才算一张票～');
      return;
    }
    HapticFeedback.mediumImpact();
    setState(() {
      _tickets.insert(
        0,
        _Ticket(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          from: from,
          to: to,
          note: _noteCtrl.text.trim(),
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
    await _save();
    _fromCtrl.clear();
    _toCtrl.clear();
    _noteCtrl.clear();
    _toast('车票收好了，随时可以翻出来看。');
  }

  Future<void> _delete(_Ticket ticket) async {
    HapticFeedback.selectionClick();
    setState(() => _tickets.remove(ticket));
    await _save();
    _toast('这张票撕掉了');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('口袋车票'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        withBubbles: false,
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              16,
              10,
              16,
              24 + MediaQuery.viewPaddingOf(context).bottom,
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.94),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.divider),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Text('🎫', style: TextStyle(fontSize: 20)),
                          SizedBox(width: 8),
                          Text(
                            '把一段行程收进票夹',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.navy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _field(
                              controller: _fromCtrl,
                              label: '从哪里出发',
                              icon: Icons.trip_origin,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _field(
                              controller: _toCtrl,
                              label: '去到哪里',
                              icon: Icons.flag_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _noteCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          hintText: '只写一句当时的心情就好…',
                          isDense: true,
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _add,
                          icon: const Icon(Icons.bookmark_add_outlined, size: 17),
                          label: const Text('收好这张票'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppColors.blue,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Text(
                      '我的票夹',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: AppColors.navy,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '${_tickets.length} 张',
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.blue),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                if (_tickets.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: const Text(
                      '票夹还是空的～\n写下第一段路吧',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                        height: 1.8,
                      ),
                    ),
                  )
                else
                  for (final ticket in _tickets)
                    _ticketCard(ticket),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    required IconData icon,
  }) {
    return TextField(
      controller: controller,
      decoration: InputDecoration(
        hintText: label,
        prefixIcon: Icon(icon, size: 16, color: AppColors.textSecondary),
        isDense: true,
        border: const OutlineInputBorder(),
      ),
    );
  }

  Widget _ticketCard(_Ticket ticket) {
    final date = DateTime.fromMillisecondsSinceEpoch(ticket.createdAt);
    final serial = (ticket.createdAt ~/ 1000).remainder(100000);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8EE),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFEAD3B3)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ticket.from,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.navy,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  ticket.to,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                    color: AppColors.blue,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            width: 18,
            height: 70,
            child: CustomPaint(painter: const _DashedLinePainter()),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (ticket.note.isNotEmpty)
                  Text(
                    '“${ticket.note}”',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                      height: 1.4,
                    ),
                  ),
                const SizedBox(height: 10),
                Text(
                  'No.$serial · ${date.month}/${date.day}',
                  style: const TextStyle(
                    fontSize: 10,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: '撕掉这张票',
            icon: const Icon(Icons.close, size: 16),
            color: AppColors.textSecondary,
            onPressed: () => _delete(ticket),
          ),
        ],
      ),
    );
  }
}

class _DashedLinePainter extends CustomPainter {
  const _DashedLinePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFFEAD3B3)
      ..strokeWidth = 1.6;
    for (double y = 0; y < size.height; y += 9) {
      canvas.drawLine(
        Offset(size.width / 2, y),
        Offset(size.width / 2, (y + 4).clamp(0.0, size.height).toDouble()),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedLinePainter oldDelegate) => false;
}
