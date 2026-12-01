import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/constants.dart';
import '../widgets/cute_background.dart';

/// 心愿清单：把想做的小事收进来，完成一个划掉一个，纯本地保存。
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key});

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen> {
  static const _key = 'wishlist_items_v1';
  final _controller = TextEditingController();
  List<_Wish> _items = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key) ?? [];
    _items = raw.map(_Wish.decode).whereType<_Wish>().toList();
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, _items.map((w) => w.encode()).toList());
  }

  void _add() {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _items.insert(0, _Wish(id: DateTime.now().microsecondsSinceEpoch, text: text));
      _controller.clear();
    });
    _save();
  }

  void _toggle(_Wish wish) {
    final done = !wish.done;
    setState(() {
      wish.done = done;
      // 完成的移到末尾，未完成保持在上方
      _items.remove(wish);
      if (done) {
        _items.add(wish);
      } else {
        _items.insert(0, wish);
      }
    });
    _save();
    if (done) {
      _celebrate();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('又完成一个小小心愿啦，好棒～'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  void _delete(_Wish wish) {
    setState(() => _items.remove(wish));
    _save();
  }

  void _celebrate() {
    // 轻量庆祝：不打断操作，用一条短暂的气泡提示即可
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
  }

  @override
  Widget build(BuildContext context) {
    final doneCount = _items.where((w) => w.done).length;
    return Scaffold(
      appBar: AppBar(
        title: const Text('心愿清单'),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: CuteBackground(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: Row(
                children: [
                  const Icon(Icons.favorite_border, size: 18, color: AppColors.blue),
                  const SizedBox(width: 6),
                  Text(
                    '想做的事，慢慢来，一件一件完成',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const Spacer(),
                  Text(
                    '已完成 $doneCount',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.mint,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            // 输入框
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _controller,
                      onSubmitted: (_) => _add(),
                      decoration: InputDecoration(
                        hintText: '写下一个小心愿…',
                        filled: true,
                        fillColor: Colors.white.withOpacity(0.9),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: const BorderSide(color: AppColors.divider),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(18),
                          borderSide: const BorderSide(color: AppColors.divider),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    decoration: const BoxDecoration(
                      color: AppColors.blue,
                      shape: BoxShape.circle,
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.add, color: Colors.white),
                      onPressed: _add,
                      tooltip: '添加心愿',
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: !_loaded
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    )
                  : _items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.cloud_outlined,
                                  size: 56, color: AppColors.sky.withOpacity(0.7)),
                              const SizedBox(height: 12),
                              Text(
                                '还没有心愿，写下第一个吧',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                          itemCount: _items.length,
                          itemBuilder: (context, index) {
                            final wish = _items[index];
                            return _WishTile(
                              wish: wish,
                              onToggle: () => _toggle(wish),
                              onDelete: () => _delete(wish),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WishTile extends StatelessWidget {
  final _Wish wish;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  const _WishTile({
    required this.wish,
    required this.onToggle,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(wish.done ? 0.7 : 0.95),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.divider),
      ),
      child: ListTile(
        leading: GestureDetector(
          onTap: onToggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: wish.done ? AppColors.mint : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(
                color: wish.done ? AppColors.mint : AppColors.sky,
                width: 2,
              ),
            ),
            child: wish.done
                ? const Icon(Icons.check, size: 18, color: Colors.white)
                : null,
          ),
        ),
        title: AnimatedDefaultTextStyle(
          duration: const Duration(milliseconds: 220),
          style: TextStyle(
            fontSize: 14,
            color: wish.done ? AppColors.textSecondary : AppColors.navy,
            decoration: wish.done ? TextDecoration.lineThrough : null,
          ),
          child: Text(wish.text),
        ),
        trailing: IconButton(
          icon: const Icon(Icons.close, size: 18, color: AppColors.textSecondary),
          onPressed: onDelete,
          tooltip: '删除',
        ),
      ),
    );
  }
}

class _Wish {
  final int id;
  final String text;
  bool done;

  _Wish({required this.id, required this.text, this.done = false});

  String encode() => '$id|${done ? 1 : 0}|${text.replaceAll('|', '／')}';

  static _Wish? decode(String raw) {
    final parts = raw.split('|');
    if (parts.length < 3) return null;
    final id = int.tryParse(parts[0]);
    if (id == null) return null;
    return _Wish(
      id: id,
      done: parts[1] == '1',
      text: parts.sublist(2).join('|').replaceAll('／', '|'),
    );
  }
}
