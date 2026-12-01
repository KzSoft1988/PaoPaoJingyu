import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';
import '../audio/online_music_service.dart';
import '../core/constants.dart';
import '../data/models/playlist_item.dart';
import '../widgets/cute_background.dart';

/// 在线搜歌返回给歌单页的结果：App 内已下载的歌曲（可直接加入歌单）。
class OnlineDownloadResult {
  final PlaylistItem song;

  /// 从下载的音频字节流解析出的真实试听时长（分:秒），解析失败为 null。
  final String? durationText;

  const OnlineDownloadResult(this.song, {this.durationText});
}

/// 在线搜歌：直连公开接口展示歌曲列表。
/// 「试听下载」App 内一键下载（无需浏览器/人机验证），下载完成后
/// 从音频字节流解析出真实试听时长并提示，自动加入歌单。
class OnlineSearchScreen extends StatefulWidget {
  const OnlineSearchScreen({super.key});

  @override
  State<OnlineSearchScreen> createState() => _OnlineSearchScreenState();
}

class _OnlineSearchScreenState extends State<OnlineSearchScreen> {
  final _service = OnlineMusicService();
  final _ctrl = TextEditingController();
  List<OnlineSong> _songs = [];
  bool _busy = false;
  String? _error;
  bool _searched = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final kw = _ctrl.text.trim();
    if (kw.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
      _searched = true;
    });
    try {
      final result = await _service.search(kw);
      if (!mounted) return;
      setState(() {
        _songs = result;
        _busy = false;
        if (result.isEmpty) _error = '没有搜到相关歌曲，换个关键词试试～';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _songs = [];
        _error = '搜索失败，请检查网络后重试';
      });
    }
  }

  /// App 内一键下载试听片段，无需浏览器/人机验证；下载完成后解析真实时长
  /// 并提示，然后加入歌单。
  Future<void> _downloadPreview(OnlineSong song) async {
    final id = const Uuid().v4();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('正在下载「${song.title}」试听片段…')),
    );
    try {
      final audio = await _service.downloadAudio(song, id);
      if (!mounted) return;
      final item = PlaylistItem(
        id: id,
        title: song.title,
        artist: song.artist,
        mood: '随便听听',
        localPath: audio.path,
        createdAt: DateTime.now(),
      );
      final len = audio.durationText;
      Navigator.pop(
        context,
        OnlineDownloadResult(item, durationText: len),
      );
    } catch (e) {
      if (!mounted) return;
      _showTip('下载失败：${e.toString().replaceAll("StateError: ", "")}');
    }
  }

  void _showTip(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(title: const Text('在线搜歌')),
      body: CuteBackground(
        withBubbles: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
              child: CuteCard(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _ctrl,
                        textInputAction: TextInputAction.search,
                        onSubmitted: (_) => _search(),
                        decoration: const InputDecoration(
                          hintText: '输入歌名或歌手，例如：大海 张雨生',
                          border: InputBorder.none,
                          prefixIcon: Icon(Icons.search, color: AppColors.blue),
                        ),
                      ),
                    ),
                    _busy
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : IconButton(
                            icon: const Icon(Icons.search, color: AppColors.blue),
                            onPressed: _search,
                          ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                '点「试听下载」App 内直接下载试听片段，下载完成后会显示实际时长',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary.withOpacity(0.9),
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 6),
            Expanded(
              child: _busy && _songs.isEmpty
                  ? const Center(
                      child: CircularProgressIndicator(color: AppColors.blue),
                    )
                  : _error != null
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(32),
                            child: Text(
                              _error!,
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 14,
                              ),
                            ),
                          ),
                        )
                      : !_searched
                          ? Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.music_note,
                                      size: 56, color: AppColors.sky.withOpacity(0.6)),
                                  const SizedBox(height: 12),
                                  Text(
                                    '输入歌名，帮小鲸鱼找歌吧',
                                    style: TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 13,
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(
                                16, 4, 16, 24 + 24),
                              itemCount: _songs.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 8),
                              itemBuilder: (context, i) =>
                                  _songCard(_songs[i]),
                            ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _songCard(OnlineSong song) {
    return CuteCard(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: 48,
            height: 48,
            child: song.coverUrl != null
                ? Image.network(
                    song.coverUrl!,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => _coverPlaceholder(),
                  )
                : _coverPlaceholder(),
          ),
        ),
        title: Text(
          song.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: AppColors.navy,
            fontSize: 14,
          ),
        ),
        subtitle: Text(
          '${song.artist}${song.album.isNotEmpty ? ' · ${song.album}' : ''}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 12,
          ),
        ),
        trailing: SizedBox(
          width: 84,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '完整 ${song.durationText}',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 6),
              SizedBox(
                height: 28,
                width: 84,
                child: OutlinedButton(
                  onPressed: () => _downloadPreview(song),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    side: const BorderSide(color: AppColors.blue),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('试听下载',
                      style: TextStyle(fontSize: 11, color: AppColors.blue)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _coverPlaceholder() => Container(
        color: AppColors.sky.withOpacity(0.25),
        child: const Icon(Icons.music_note, color: AppColors.blue, size: 24),
      );
}
