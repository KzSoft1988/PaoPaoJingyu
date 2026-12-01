import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants.dart';
import '../data/database.dart';
import '../data/models/novel.dart';
import '../data/repositories/novel_repository.dart';
import 'chapter_manage_screen.dart';

/// 三种阅读主题：普通 / 护眼 / 夜间。索引持久化到 kv。
const _themes = [
  {'bg': Color(0xFFFFFDF7), 'fg': Color(0xFF2C3E50), 'name': '普通'},
  {'bg': Color(0xFFE3F0DC), 'fg': Color(0xFF2F4730), 'name': '护眼'},
  {'bg': Color(0xFF1B2430), 'fg': Color(0xFFC8D2DC), 'name': '夜间'},
];

const _kTheme = 'reader_theme';
const _kFontSize = 'reader_font_size';

/// 小说阅读器：按字符分页 + 翻页 + 字号/主题 + 进度自动保存 + 章节目录。
class ReaderScreen extends StatefulWidget {
  final Novel novel;
  const ReaderScreen({super.key, required this.novel});

  @override
  State<ReaderScreen> createState() => _ReaderScreenState();
}

class _ReaderScreenState extends State<ReaderScreen> {
  late final NovelRepository _repo;
  late final AppDatabase _db;
  late Novel _novel;

  String _text = '';
  List<Chapter> _chapters = [];
  PageController? _pageCtrl;

  int _themeIndex = 0;
  double _fontSize = 20;
  int _charsPerPage = 400;
  int _currentPage = 0;
  bool _showToolbar = true;
  bool _loading = true;
  String _errorMsg = '';
  int _fileSize = 0;
  Timer? _watchdog;

  /// 阅读器内显示的版本标记，用于确认手机上安装的包版本。
  static const _versionTag = 'v3.6';

  /// 翻页动画时长与曲线。
  static const _pageDuration = Duration(milliseconds: 220);

  Color get _bg => _themes[_themeIndex]['bg'] as Color;
  Color get _fg => _themes[_themeIndex]['fg'] as Color;

  int get _totalPages {
    if (_loading || _text.isEmpty) return 1;
    return (_text.length / _charsPerPage).ceil();
  }

  PageController get _pageCtrlSafe =>
      _pageCtrl ??= PageController();

  @override
  void initState() {
    super.initState();
    _db = context.read<AppDatabase>();
    _repo = NovelRepository(_db);
    _novel = widget.novel;
    _bootstrap();
  }

  Future<void> _bootstrap() async {
    // 看门狗：无论底层发生什么，10 秒后必定结束加载并给出提示。
    _watchdog = Timer(const Duration(seconds: 10), () {
      if (mounted && _loading) {
        _errorMsg = '加载超时：正文读取被卡住了。\n请退出这本书重新打开试试。\n（泡泡鲸鱼 $_versionTag）';
        setState(() => _loading = false);
      }
    });
    try {
      // 读取偏好（各自限时，防止某个查询卡住整个流程）
      final themeStr = await _db
          .getSetting(_kTheme)
          .timeout(const Duration(seconds: 3), onTimeout: () => null);
      final fontStr = await _db
          .getSetting(_kFontSize)
          .timeout(const Duration(seconds: 3), onTimeout: () => null);
      _themeIndex = int.tryParse(themeStr ?? '') ?? 0;
      if (_themeIndex < 0 || _themeIndex >= _themes.length) _themeIndex = 0;
      _fontSize = double.tryParse(fontStr ?? '') ?? 20;
    } catch (_) {}

    // 读取正文（allowMalformed：哪怕字节有损坏也尽量显示出来，绝不抛异常）
    try {
      final file = File(_novel.filePath);
      final exists = await file
          .exists()
          .timeout(const Duration(seconds: 3), onTimeout: () => false);
      if (exists) {
        _fileSize = await file
            .length()
            .timeout(const Duration(seconds: 3), onTimeout: () => 0);
        if (_fileSize > 0) {
          _text = await file
              .readAsString(encoding: const Utf8Codec(allowMalformed: true))
              .timeout(const Duration(seconds: 8), onTimeout: () => '');
        }
      }
    } catch (_) {
      _text = '';
    }

    // 章节列表
    try {
      _chapters = await _repo
          .chapters(_novel.id)
          .timeout(const Duration(seconds: 3), onTimeout: () => const []);
    } catch (_) {
      _chapters = const [];
    }

    // 失败原因诊断
    if (_text.isEmpty && _errorMsg.isEmpty) {
      if (_fileSize == 0) {
        _errorMsg = '正文文件不存在或已为空（${_fileSize} 字节）。\n'
            '可能是文件被系统清理，请回到书架删除本书后重新导入 TXT。\n'
            '（泡泡鲸鱼 $_versionTag）';
      } else {
        _errorMsg = '正文读取超时（文件 $_fileSize KB）。\n'
            '请退出本书重新打开试试；若反复出现，请删除后重新导入。\n'
            '（泡泡鲸鱼 $_versionTag）';
      }
    }

    try {
      _recalcCharsPerPage();
      // 由保存的字符偏移反推起始页
      final savedPage =
          (_novel.lastOffset / _charsPerPage).floor().clamp(0, _totalPages - 1);
      _currentPage = savedPage;
      _pageCtrl ??= PageController(initialPage: savedPage);
    } catch (_) {
      _pageCtrl ??= PageController();
    }
    _watchdog?.cancel();
    if (mounted) setState(() => _loading = false);
  }

  /// 依据屏幕尺寸与字号估算每页字符数（中文按一字一宽）。
  void _recalcCharsPerPage() {
    final size = MediaQuery.sizeOf(context);
    final lineHeight = _fontSize * 1.55;
    final usableH = (size.height - 150).clamp(200.0, 1200.0);
    final usableW = (size.width - 40).clamp(200.0, 900.0);
    final charsPerLine = (usableW / _fontSize).floor();
    final linesPerPage = (usableH / lineHeight).floor();
    _charsPerPage = (charsPerLine * linesPerPage * 0.96).floor().clamp(120, 3000);
  }

  String _pageText(int page) {
    if (_loading) return '正在加载正文…\n（一般 1 秒内完成；\n若长时间停留请截图反馈）';
    if (_errorMsg.isNotEmpty) return _errorMsg;
    final start = page * _charsPerPage;
    if (start >= _text.length) return '';
    final end = (start + _charsPerPage).clamp(0, _text.length);
    return _text.substring(start, end);
  }

  /// 当前页属于哪一章（按起始偏移判断）。
  Chapter? get _currentChapter {
    if (_chapters.isEmpty) return null;
    final offset = _currentPage * _charsPerPage;
    Chapter? found;
    for (final c in _chapters) {
      if (c.startOffset <= offset) found = c;
      if (c.startOffset > offset) break;
    }
    return found ?? _chapters.first;
  }

  void _saveProgress() {
    final offset = _currentPage * _charsPerPage;
    _novel = _novel.copyWith(lastOffset: offset);
    _repo.saveProgress(_novel.id, offset);
  }

  /// 下一页（下滑 / 点击右侧 / 底部按钮共用）
  void _nextPage() {
    if (_currentPage < _totalPages - 1) {
      _pageCtrlSafe.nextPage(
          duration: _pageDuration, curve: Curves.easeOut);
    }
  }

  /// 上一页（上滑 / 点击左侧 / 底部按钮共用）
  void _prevPage() {
    if (_currentPage > 0) {
      _pageCtrlSafe.previousPage(
          duration: _pageDuration, curve: Curves.easeOut);
    }
  }

  /// 点击页面：左侧 1/3 上一页，右侧 1/3 下一页，中间呼出/隐藏工具栏。
  void _onPageTap(double globalX) {
    final width = MediaQuery.sizeOf(context).width;
    if (globalX < width / 3) {
      _prevPage();
    } else if (globalX > width * 2 / 3) {
      _nextPage();
    } else {
      setState(() => _showToolbar = !_showToolbar);
    }
  }

  void _changeTheme(int index) {
    setState(() => _themeIndex = index);
    _db.setSetting(_kTheme, '$index');
  }

  void _changeFontSize(double value) {
    // 先按旧分页算出当前字符偏移，改字号后重新定位到同一位置。
    final oldOffset = _currentPage * _charsPerPage;
    setState(() {
      _fontSize = value;
      _recalcCharsPerPage();
    });
    _db.setSetting(_kFontSize, value.toStringAsFixed(1));
    final newPage = (oldOffset / _charsPerPage).floor().clamp(0, _totalPages - 1);
    _pageCtrlSafe.jumpToPage(newPage);
    _currentPage = newPage;
    _saveProgress();
  }

  void _openChapterDrawer() async {
    final target = await showModalBottomSheet<Chapter>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ChapterListSheet(
        chapters: _chapters,
        text: _text,
        currentChapterId: _currentChapter?.id,
      ),
    );
    if (target == null || !mounted) return;
    final page = (target.startOffset / _charsPerPage).floor().clamp(0, _totalPages - 1);
    _pageCtrlSafe.animateToPage(page,
        duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
  }

  void _openChapterManage() async {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ChapterManageScreen(novel: _novel, text: _text),
    ));
    if (!mounted) return;
    // 章节可能被改动，重新加载
    _chapters = await _repo.chapters(_novel.id);
    setState(() {});
  }

  @override
  void dispose() {
    _watchdog?.cancel();
    _saveProgress();
    _pageCtrl?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chapter = _currentChapter;
    return Scaffold(
      backgroundColor: _bg,
      appBar: _showToolbar
          ? AppBar(
              backgroundColor: _bg,
              foregroundColor: _fg,
              elevation: 0,
              title: Text(
                _novel.title,
                style: TextStyle(color: _fg, fontSize: 16),
                overflow: TextOverflow.ellipsis,
              ),
              actions: [
                IconButton(
                  icon: const Icon(Icons.menu_book_outlined),
                  tooltip: '章节目录',
                  onPressed: _openChapterDrawer,
                ),
                IconButton(
                  icon: Icon(_themeIndex == 2
                      ? Icons.wb_sunny_outlined
                      : Icons.brightness_4_outlined),
                  tooltip: '切换主题（普通/护眼/夜间）',
                  onPressed: () => _changeTheme((_themeIndex + 1) % _themes.length),
                ),
                IconButton(
                  icon: const Icon(Icons.text_fields),
                  tooltip: '章节管理',
                  onPressed: _openChapterManage,
                ),
              ],
            )
          : null,
      body: Stack(
              children: [
                // 正文分页：垂直滑动翻页（上滑下一页 / 下滑上一页），
                // 与主流小说 App 一致；轻点左/中/右区域也能翻页或呼出菜单。
                PageView.builder(
                  controller: _pageCtrlSafe,
                  scrollDirection: Axis.vertical,
                  itemCount: _totalPages,
                  onPageChanged: (i) {
                    setState(() => _currentPage = i);
                    _saveProgress();
                  },
                  itemBuilder: (_, i) => GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _onPageTap(d.globalPosition.dx),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 44),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text(
                          _pageText(i),
                          style: TextStyle(
                            color: _fg,
                            fontSize: _fontSize,
                            height: 1.55,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                // 顶部章节信息（工具栏隐藏时也显示，轻提示）
                if (!_showToolbar && chapter != null)
                  SafeArea(
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        margin: const EdgeInsets.only(top: 8),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                        decoration: BoxDecoration(
                          color: _fg.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          chapter.title,
                          style: TextStyle(color: _fg.withOpacity(0.6), fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ),
                // 底部工具栏
                if (_showToolbar)
                  Align(
                    alignment: Alignment.bottomCenter,
                    child: _buildBottomBar(),
                  ),
              ],
            ),
    );
  }

  Widget _buildBottomBar() {
    final percent = _totalPages <= 1
        ? 0
        : (_currentPage / (_totalPages - 1) * 100).round();
    return Container(
      decoration: BoxDecoration(
        color: _bg,
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.08), blurRadius: 8)],
      ),
      padding: EdgeInsets.only(
        left: 12,
        right: 12,
        top: 10,
        bottom: 14 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 字号滑块
          Row(
            children: [
              Icon(Icons.text_decrease, color: _fg.withOpacity(0.6), size: 18),
              Expanded(
                child: Slider(
                  value: _fontSize,
                  min: 14,
                  max: 32,
                  divisions: 9,
                  activeColor: AppColors.blue,
                  onChanged: _changeFontSize,
                ),
              ),
              Icon(Icons.text_increase, color: _fg.withOpacity(0.6), size: 18),
            ],
          ),
          // 翻页 + 页码 + 进度
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TextButton.icon(
                onPressed: _currentPage > 0 ? _prevPage : null,
                icon: const Icon(Icons.keyboard_arrow_up),
                label: const Text('上一页'),
              ),
              Column(
                children: [
                  Text(
                    '${_currentPage + 1} / $_totalPages 页',
                    style: TextStyle(color: _fg, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '$percent% · 泡泡鲸鱼 $_versionTag',
                    style: TextStyle(color: _fg.withOpacity(0.6), fontSize: 11),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: _currentPage < _totalPages - 1 ? _nextPage : null,
                icon: const Icon(Icons.keyboard_arrow_down),
                label: const Text('下一页'),
              ),
            ],
          ),
          // 操作提示
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(
              '上下滑动翻页 · 点左侧/右侧翻页 · 点中间呼出菜单',
              style: TextStyle(color: _fg.withOpacity(0.45), fontSize: 10),
            ),
          ),
        ],
      ),
    );
  }
}

/// 章节目录底部弹层
class _ChapterListSheet extends StatelessWidget {
  final List<Chapter> chapters;
  final String text;
  final String? currentChapterId;
  const _ChapterListSheet({
    required this.chapters,
    required this.text,
    this.currentChapterId,
  });

  String _preview(Chapter c) {
    final end = (c.startOffset + 60).clamp(0, text.length);
    if (c.startOffset >= text.length) return '';
    return text.substring(c.startOffset, end).replaceAll('\n', ' ').trim();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: const EdgeInsets.only(top: 12),
      child: Column(
        children: [
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.divider,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('章节目录',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppColors.navy)),
                Text('共 ${chapters.length} 章', style: const TextStyle(color: AppColors.textSecondary)),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: chapters.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final c = chapters[i];
                final active = c.id == currentChapterId;
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: active ? AppColors.blue : AppColors.divider,
                    child: Text('${i + 1}',
                        style: TextStyle(color: active ? Colors.white : AppColors.textSecondary, fontSize: 12)),
                  ),
                  title: Text(c.title,
                      style: TextStyle(
                          fontWeight: active ? FontWeight.bold : FontWeight.normal,
                          color: active ? AppColors.blue : AppColors.textPrimary)),
                  subtitle: Text(
                    _preview(c),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                  onTap: () => Navigator.pop(context, c),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
