import 'dart:io';

import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import '../audio/local_audio_service.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../data/models/playlist_item.dart';
import '../data/repositories/playlist_repository.dart';
import '../widgets/cute_background.dart';
import '../widgets/static_character.dart';
import 'online_search_screen.dart';
import 'player_screen.dart';

class PlaylistScreen extends StatefulWidget {
  const PlaylistScreen({super.key});

  @override
  State<PlaylistScreen> createState() => _PlaylistScreenState();
}

class _PlaylistScreenState extends State<PlaylistScreen> {
  late final PlaylistRepository _repo;
  // 全局共享音频服务：迷你播放条 / 播放页共用同一个播放器，页面销毁不停止播放。
  late final LocalAudioService _audio;
  final _searchCtrl = TextEditingController();
  List<PlaylistItem> _items = [];
  String _mood = '全部';
  CharacterState _characterState = CharacterState.idle;

  @override
  void initState() {
    super.initState();
    _repo = PlaylistRepository(context.read<AppDatabase>());
    _audio = LocalAudioService.shared;
    _searchCtrl.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    // 注意：_audio 是全局共享实例，绝不能在这里 dispose，否则切页面会杀掉播放。
    super.dispose();
  }

  Future<void> _load() async {
    final items = await _repo.list(mood: _mood, keyword: _searchCtrl.text);
    if (!mounted) return;
    setState(() => _items = items);
  }

  /// 清除歌曲：有搜索词时只清筛选结果，否则清空全部，均需二次确认。
  Future<void> _clearSongs() async {
    final hasFilter = _searchCtrl.text.trim().isNotEmpty || _mood != '全部';
    final scope = _searchCtrl.text.trim().isNotEmpty
        ? '搜索「${_searchCtrl.text.trim()}」的结果'
        : (_mood != '全部' ? '「$_mood」分类下的歌曲' : '全部歌曲');
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('确认清除？'),
        content: Text('将删除$scope（${_items.length} 首），此操作不可恢复。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('取消')),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.redAccent),
            child: const Text('确认清除'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final count = hasFilter
        ? await _repo.clearFiltered(
            mood: _mood, keyword: _searchCtrl.text)
        : await _repo.clearAll();
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('已清除 $count 首歌曲')),
      );
    }
  }

  /// 把导入结果反馈给用户：可播放的进歌单，无法解析的明确列出并跳过。
  void _showImportOutcome(ImportResult result) {
    if (!mounted) return;
    final names = result.failed.take(3).join('、');
    final more = result.failed.length > 3 ? '等 ${result.failed.length} 首' : '';
    String msg;
    if (result.isEmpty) {
      msg = result.hasFailures
          ? '$names$more 无法解析，未加入歌单（换 mp3 / m4a 再试试）'
          : '没有选择歌曲';
    } else if (result.hasFailures) {
      msg = '已导入 ${result.songs.length} 首；跳过 $names$more（无法解析）';
    } else {
      msg = '已导入 ${result.songs.length} 首，歌名和歌手已自动补齐～';
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), duration: const Duration(seconds: 5)),
    );
  }

  /// 从本地导入歌曲，自动读取文件里的歌名/歌手补齐后批量写入歌单。
  Future<void> _importLocal() async {
    try {
      final result = await _audio.pickAndImport();
      if (result.songs.isNotEmpty) {
        final items = result.songs
            .map((s) => PlaylistItem(
                  id: s.id,
                  title: s.title,
                  artist: s.artist,
                  mood: _mood == '全部' ? '随便听听' : _mood,
                  localPath: s.localPath,
                  createdAt: DateTime.now(),
                ))
            .toList();
        await _repo.addAll(items);
        await _load();
      }
      _showImportOutcome(result);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('导入失败，请检查文件是否可读')),
        );
      }
    }
  }

  /// 在线搜歌：打开搜索页。App 内试听下载的结果直接加入歌单，
  /// 提示里带从音频解析出的真实试听时长。
  Future<void> _onlineSearch() async {
    final result = await Navigator.of(context).push<OnlineDownloadResult>(
      MaterialPageRoute(builder: (_) => const OnlineSearchScreen()),
    );
    if (result == null || !mounted) return;
    await _repo.addAll([result.song]);
    await _load();
    if (mounted) {
      final len = result.durationText;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(
            '「${result.song.title}」已加入歌单${len != null ? '（试听片段 $len）' : ''}')),
      );
    }
  }

  /// 扫描系统「下载 / 音乐」目录的音频，勾选后自动导入歌单。
  Future<void> _scanDownloads() async {
    // 申请读取音频权限（Android 13+ READ_MEDIA_AUDIO / 低版本 READ_EXTERNAL_STORAGE）。
    final status = await Permission.audio.request();
    if (!status.isGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('需要允许读取音频权限，才能扫描下载目录')),
        );
      }
      return;
    }

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('正在扫描下载目录…')),
      );
    }
    final files = await _audio.scanDownloadAudio();
    if (!mounted) return;
    if (files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('下载目录里没有找到音频，先去在线搜歌下载几首吧～')),
      );
      return;
    }

    // 让用户勾选要导入的文件（默认全选），避免误导入系统音频。
    final picked = await showDialog<Set<String>>(
      context: context,
      builder: (_) => _ScanPickDialog(files: files),
    );
    if (picked == null || picked.isEmpty) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('正在导入 ${picked.length} 首…')),
    );
    final result = await _audio.importFromPaths(picked.toList());
    if (!mounted) return;
    if (result.songs.isNotEmpty) {
      final items = result.songs
          .map((s) => PlaylistItem(
                id: s.id,
                title: s.title,
                artist: s.artist,
                mood: _mood == '全部' ? '随便听听' : _mood,
                localPath: s.localPath,
                createdAt: DateTime.now(),
              ))
          .toList();
      await _repo.addAll(items);
      await _load();
    }
    _showImportOutcome(result);
  }

  /// 为条目关联本地下载的歌曲。
  Future<void> _attachLocal(PlaylistItem item) async {
    String? path;
    try {
      path = await _audio.pickAndStore(item.id);
    } on UnsupportedAudioException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
      return;
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('关联失败，请检查文件是否可读')),
        );
      }
      return;
    }
    if (path == null) return;
    await _repo.update(item.copyWith(localPath: path));
    await _load();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('已关联本地音乐，点一下就能播放啦')),
      );
    }
  }

  Future<void> _play(PlaylistItem item) async {
    if (item.localPath == null) {
      await _attachLocal(item);
      return;
    }
    final index = _items.indexWhere((e) => e.id == item.id);
    if (index < 0) return;
    // 打开独立播放页，由播放页负责起播与切歌。
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerScreen(
          songs: _items,
          initialIndex: index,
          audio: _audio,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  /// 撒娇请求：心情模式或特定时段，小女孩请求播放。
  Future<void> _plead() async {
    setState(() => _characterState = CharacterState.pleading);
    final pending = await _repo.list(onlyPending: true);
    if (pending.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('想听清单还是空的，先加几首吧～')),
        );
      }
      setState(() => _characterState = CharacterState.waiting);
      return;
    }
    final song = pending.first;
    final satisfied = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('小鲸鱼撒娇啦'),
        content: Text(
          '「${song.title}${song.artist != null ? ' - ${song.artist}' : ''}」\n\n现在放来听听嘛～（不想也没关系呀）',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('稍后再说'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.blue),
            child: const Text('满足她'),
          ),
        ],
      ),
    );
    if (satisfied == true) {
      await _repo.update(song.copyWith(done: true));
      setState(() => _characterState = CharacterState.happy);
      await _load();
      if (song.localPath != null) await _play(song);
    } else {
      setState(() => _characterState = CharacterState.waiting);
    }
  }

  /// 固定单行的小按钮：即使用户把系统字体调大，也不会把文字挤成两行。
  Widget _inputButton(IconData icon, String label, VoidCallback onTap, double width) {
    return SizedBox(
      width: width,
      height: 38,
      child: OutlinedButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 16),
        label: Text(
          label,
          style: const TextStyle(fontSize: 12),
          softWrap: false,
          overflow: TextOverflow.visible,
        ),
        style: OutlinedButton.styleFrom(
          visualDensity: VisualDensity.compact,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          side: const BorderSide(color: AppColors.divider),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(19)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('心情歌单')),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 88 + MediaQuery.viewPaddingOf(context).bottom),
                children: [
                  // 添加入口（统一放在模块顶部）
                  CuteCard(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          children: [
                            Icon(Icons.add_circle_outline,
                                color: AppColors.blue, size: 18),
                            SizedBox(width: 6),
                            Text('把想听的歌给她',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.navy)),
                          ],
                        ),
                        const SizedBox(height: 10),
                        LayoutBuilder(
                          builder: (context, constraints) {
                            final w = (constraints.maxWidth - 16) / 3;
                            return Row(
                              children: [
                                _inputButton(Icons.folder_open, '本地导入',
                                    _importLocal, w),
                                const SizedBox(width: 8),
                                _inputButton(
                                    Icons.cloud_download_outlined,
                                    '在线搜歌', _onlineSearch, w),
                                const SizedBox(width: 8),
                                _inputButton(
                                    Icons.download_for_offline_outlined,
                                    '扫描下载', _scanDownloads, w),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 角色 + 撒娇入口
                  CuteCard(
                    // 与整体蓝绿主题一致，去掉原来突兀的橙色底。
                    color: AppColors.sky.withOpacity(0.14),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    child: Row(
                      children: [
                        StaticCharacter(
                          state: _characterState,
                          size: 70,
                          onTap: _plead,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const Text('想听清单',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: AppColors.navy)),
                              const SizedBox(height: 8),
                              FilledButton.tonal(
                                onPressed: _plead,
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  minimumSize: const Size(0, 34),
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: const Text('让她点歌'),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  // 搜索 + 清除
                  Row(
                    children: [
                      Expanded(
                        child: CuteCard(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 2),
                          child: TextField(
                            controller: _searchCtrl,
                            decoration: InputDecoration(
                              hintText: '搜索歌名或歌手…',
                              prefixIcon:
                                  const Icon(Icons.search, color: AppColors.blue),
                              suffixIcon: _searchCtrl.text.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(Icons.clear, size: 18),
                                      tooltip: '清空搜索',
                                      onPressed: () => _searchCtrl.clear(),
                                    )
                                  : null,
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 44,
                        child: OutlinedButton.icon(
                          onPressed: _items.isEmpty ? null : _clearSongs,
                          icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                          label: const Text('清除', style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.redAccent,
                            side: const BorderSide(color: Colors.redAccent),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(20)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  // 心情筛选
                  SizedBox(
                    height: 38,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      children: [
                        for (final m in ['全部', ...AppStrings.moods])
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(m),
                              selected: _mood == m,
                              selectedColor: AppColors.sky.withOpacity(0.45),
                              onSelected: (_) => setState(() {
                                _mood = m;
                                _load();
                              }),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_items.isEmpty)
                    CuteCard(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.music_note, size: 44, color: AppColors.sky),
                          const SizedBox(height: 8),
                          Text(
                            _searchCtrl.text.trim().isNotEmpty || _mood != '全部'
                                ? '没有匹配的歌曲～\n换个关键词或分类试试'
                                : '还没有想听的歌～\n在线搜歌或扫描下载导入给小鲸鱼吧',
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: AppColors.textSecondary),
                          ),
                        ],
                      ),
                    )
                  else
                    for (final item in _items)
                      ValueListenableBuilder<String?>(
                        valueListenable: _audio.currentId,
                        builder: (context, currentId, _) {
                          final playing = currentId == item.id;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 260),
                              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
                              decoration: BoxDecoration(
                                // 正在播放的歌曲用渐变高亮 + 蓝色描边，明显区别于普通卡片。
                                gradient: playing
                                    ? const LinearGradient(
                                        colors: [Color(0xFFDCEEFF), Color(0xFFE8FBF4)],
                                        begin: Alignment.centerLeft,
                                        end: Alignment.centerRight,
                                      )
                                    : null,
                                color: playing ? null : Colors.white.withOpacity(0.92),
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: playing ? AppColors.blue : AppColors.divider,
                                  width: playing ? 1.8 : 1.2,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x1A4E90D6),
                                    blurRadius: 14,
                                    offset: Offset(0, 6),
                                  ),
                                ],
                              ),
                              child: ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: CircleAvatar(
                                  backgroundColor: playing
                                      ? AppColors.blue
                                      : (item.localPath != null
                                          ? AppColors.mint
                                          : AppColors.sky),
                                  child: Icon(
                                    playing && _audio.isPlaying.value
                                        ? Icons.equalizer
                                        : (item.localPath != null
                                            ? Icons.play_arrow
                                            : (item.done ? Icons.check : Icons.music_note)),
                                    color: Colors.white,
                                    size: 18,
                                  ),
                                ),
                                title: Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        item.title,
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          color: playing ? AppColors.blue : AppColors.navy,
                                          decoration:
                                              item.done ? TextDecoration.lineThrough : null,
                                        ),
                                      ),
                                    ),
                                    if (playing)
                                      Container(
                                        margin: const EdgeInsets.only(left: 6),
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.blue.withOpacity(0.14),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: const Text(
                                          '正在播放',
                                          style: TextStyle(
                                            fontSize: 10,
                                            color: AppColors.blue,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                subtitle: Text(
                                  '${item.artist ?? '未知歌手'} · ${item.mood}'
                                  '${item.localPath != null ? ' · 已关联本地音乐' : ''}',
                                  style: const TextStyle(fontSize: 12),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(
                                        item.localPath == null
                                            ? Icons.attach_file
                                            : (playing && _audio.isPlaying.value
                                                ? Icons.pause_circle
                                                : Icons.play_circle),
                                        color: AppColors.blue,
                                      ),
                                      tooltip:
                                          item.localPath == null ? '关联本地音乐' : '播放 / 暂停',
                                      onPressed: () => _play(item),
                                    ),
                                    IconButton(
                                      icon: const Icon(Icons.delete_outline,
                                          size: 20, color: AppColors.textSecondary),
                                      onPressed: () async {
                                        await _repo.delete(item.id);
                                        await _load();
                                      },
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                ],
              ),
            ),
            // 旧版歌单页底部播放条已移除：全局顶部 MiniPlayerBar 在
            // HomeScreen 悬浮显示，所有页面统一只有这一个播放控制器。
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

/// 扫描下载目录后的文件勾选对话框：默认全选，用户可取消不想导入的音频。
class _ScanPickDialog extends StatefulWidget {
  final List<Map<String, dynamic>> files;
  const _ScanPickDialog({required this.files});

  @override
  State<_ScanPickDialog> createState() => _ScanPickDialogState();
}

class _ScanPickDialogState extends State<_ScanPickDialog> {
  late final Set<String> _selected =
      widget.files.map((f) => f['path'] as String).toSet();

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      title: const Text('选择要导入的歌曲'),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('找到 ${widget.files.length} 个音频，已选 ${_selected.length}',
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary)),
                  TextButton(
                    onPressed: () => setState(() {
                      if (_selected.length == widget.files.length) {
                        _selected.clear();
                      } else {
                        _selected.addAll(
                            widget.files.map((f) => f['path'] as String));
                      }
                    }),
                    child: Text(_selected.length == widget.files.length
                        ? '全不选'
                        : '全选'),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: widget.files.length,
                itemBuilder: (_, i) {
                  final f = widget.files[i];
                  final path = f['path'] as String;
                  return CheckboxListTile(
                    dense: true,
                    value: _selected.contains(path),
                    title: Text(f['name'] as String,
                        maxLines: 1, overflow: TextOverflow.ellipsis),
                    onChanged: (v) => setState(() {
                      if (v == true) {
                        _selected.add(path);
                      } else {
                        _selected.remove(path);
                      }
                    }),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: const Text('取消')),
        FilledButton(
          onPressed: () => Navigator.pop(context, _selected),
          child: Text('导入 ${_selected.length} 首'),
        ),
      ],
    );
  }
}
