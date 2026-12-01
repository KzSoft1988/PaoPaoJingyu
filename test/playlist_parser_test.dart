import 'package:flutter_test/flutter_test.dart';
import 'package:bubble_whale/data/playlist_parser.dart';

void main() {
  group('PlaylistParser', () {
    test('制表符拆分', () {
      final r = PlaylistParser.parse('晴天\t周杰伦');
      expect(r.length, 1);
      expect(r[0].title, '晴天');
      expect(r[0].artist, '周杰伦');
    });

    test('带空格短横线拆分（歌名在前）', () {
      final r = PlaylistParser.parse('晴天 - 周杰伦');
      expect(r[0].title, '晴天');
      expect(r[0].artist, '周杰伦');
    });

    test('歌手提示词在左侧时反向', () {
      final r = PlaylistParser.parse('五月天乐队 - 倔强');
      expect(r[0].title, '倔强');
      expect(r[0].artist, '五月天乐队');
    });

    test('整行歌名兜底', () {
      final r = PlaylistParser.parse('夜曲');
      expect(r[0].title, '夜曲');
      expect(r[0].artist, isNull);
    });

    test('多行混合输入', () {
      final r = PlaylistParser.parse('晴天\t周杰伦\n稻香 - 周杰伦\n夜曲');
      expect(r.length, 3);
    });
  });
}
