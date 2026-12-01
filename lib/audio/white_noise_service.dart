import 'package:audioplayers/audioplayers.dart';

/// 白噪音种类：全部使用打包进 App 的真实录音音源（开源 CC0 / Pixabay 许可），
/// 不再用代码合成，听感自然；雷雨天音源为真实雷雨录音，含真实雷声。
enum NoiseKind {
  rain('雨声', '🌧️', 'noise_rain_window.mp3'),
  drizzle('小雨', '🌦️', 'noise_light_rain.mp3'),
  thunderstorm('雷雨天', '⛈️', 'noise_thunder.mp3'),
  storm('暴雨', '🌧️', 'noise_heavy_rain.mp3'),
  waves('海浪', '🌊', 'noise_waves.mp3'),
  forest('森林', '🌲', 'noise_forest.mp3'),
  cafe('咖啡馆', '☕', 'noise_cafe.mp3');

  final String label;
  final String emoji;
  final String asset;
  const NoiseKind(this.label, this.emoji, this.asset);
}

class WhiteNoiseService {
  final AudioPlayer _player = AudioPlayer();
  NoiseKind? _current;
  bool _playing = false;
  double _volume = 0.65;

  bool isPlaying(NoiseKind kind) => _current == kind && _playing;

  Future<void> play(NoiseKind kind) async {
    if (_current == kind) {
      if (_playing) {
        await _player.pause();
        _playing = false;
      } else {
        await _player.resume();
        _playing = true;
      }
      return;
    }
    await _player.stop();
    await _player.setReleaseMode(ReleaseMode.loop);
    await _player.play(AssetSource('audio/${kind.asset}'), volume: _volume);
    _current = kind;
    _playing = true;
  }

  Future<void> stop() async {
    await _player.stop();
    _current = null;
    _playing = false;
  }

  Future<void> setVolume(double v) async {
    _volume = v;
    await _player.setVolume(v);
  }

  void dispose() => _player.dispose();
}
