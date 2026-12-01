import 'dart:async';
import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// AI 情感增强结果
class AiEnhanceResult {
  final String message; // ≤60 字
  final String guess; // ≤30 字，含不确定措辞
  final bool fromAi;

  const AiEnhanceResult({
    required this.message,
    required this.guess,
    this.fromAi = true,
  });
}

/// DeepSeek OpenAI 兼容流式客户端。
/// Key 由用户在设置页手填，存 flutter_secure_storage，不硬编码。
class DeepSeekService {
  static const baseUrl = 'https://api.deepseek.com';
  static const model = 'deepseek-flash';
  static const _kKey = 'deepseek.api_key';
  static const _kEnabled = 'deepseek.enabled';

  final FlutterSecureStorage _storage;
  Dio? _dio;
  CancelToken? _cancelToken;

  DeepSeekService({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  Dio get _client {
    if (_dio != null) return _dio!;
    _dio = Dio(BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 3),
      receiveTimeout: const Duration(seconds: 5),
      sendTimeout: const Duration(seconds: 3),
      headers: {'Content-Type': 'application/json'},
    ));
    return _dio!;
  }

  Future<bool> isEnabled() async =>
      await _storage.read(key: _kEnabled) == 'true';

  Future<void> setEnabled(bool value) async =>
      _storage.write(key: _kEnabled, value: value.toString());

  Future<String?> getKey() => _storage.read(key: _kKey);

  Future<bool> hasKey() async => (await getKey())?.isNotEmpty == true;

  /// 保存前做一次最小请求验证 Key 有效性。
  /// 返回 (是否有效, 说明文案)。校验专用放宽超时，避免弱网下一闪而过像"无反应"。
  Future<({bool ok, String message})> validateKey(String key) async {
    if (key.trim().isEmpty) return (ok: false, message: 'Key 不能为空');
    if (!key.trim().startsWith('sk-')) {
      return (ok: false, message: 'Key 格式不对，应以 sk- 开头');
    }
    try {
      final probe = Dio(BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 6),
        receiveTimeout: const Duration(seconds: 8),
        sendTimeout: const Duration(seconds: 6),
      ));
      final res = await probe.post(
        '/v1/chat/completions',
        data: {
          // 校验用通用模型，避免 flash 模型不可用时误判 Key 无效
          'model': 'deepseek-chat',
          'messages': [
            {'role': 'user', 'content': 'ping'}
          ],
          'max_tokens': 1,
          'stream': false,
        },
        options: Options(headers: {'Authorization': 'Bearer ${key.trim()}'}),
      ).timeout(
        const Duration(seconds: 10),
        onTimeout: () => throw TimeoutException('校验超时'),
      );
      probe.close();
      if (res.statusCode == 200) return (ok: true, message: '连接成功');
      return (ok: false, message: '服务器返回 ${res.statusCode}');
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 401 || code == 403) {
        return (ok: false, message: 'Key 无效或已过期（$code）');
      }
      if (e.type == DioExceptionType.connectionTimeout ||
          e.type == DioExceptionType.receiveTimeout ||
          e.type == DioExceptionType.sendTimeout) {
        return (ok: false, message: '连接超时，请检查网络或代理');
      }
      return (ok: false, message: '网络异常：${e.type.name}');
    } catch (e) {
      return (ok: false, message: '校验失败：$e');
    }
  }

  Future<void> saveKey(String key) => _storage.write(key: _kKey, value: key.trim());

  Future<void> deleteKey() => _storage.delete(key: _kKey);

  /// 流式改写备忘文案 + AI 推测（≤5s 总截止，3s 首字超时）。
  /// 超时或异常一律返回本地降级模板。
  Future<AiEnhanceResult> enhance(String memoText) async {
    final key = await getKey();
    if (key == null || key.isEmpty) return _fallback(memoText);

    _cancelToken?.cancel();
    final cancelToken = CancelToken();
    _cancelToken = cancelToken;

    final buffer = StringBuffer();
    var firstToken = false;
    var finished = false;

    final hardDeadline = Timer(const Duration(seconds: 5), () {
      if (!finished && !cancelToken.isCancelled) {
        cancelToken.cancel('total timeout');
      }
    });
    final firstTokenTimer = Timer(const Duration(seconds: 3), () {
      if (!firstToken && !finished && !cancelToken.isCancelled) {
        cancelToken.cancel('first-token timeout');
      }
    });

    try {
      final res = await _client.post(
        '/v1/chat/completions',
        data: {
          'model': model,
          'stream': true,
          'max_tokens': 150,
          'thinking': {'type': 'disabled'},
          'messages': [
            {'role': 'system', 'content': _systemPrompt},
            {'role': 'user', 'content': memoText},
          ],
        },
        options: Options(
          headers: {'Authorization': 'Bearer $key'},
          responseType: ResponseType.stream,
        ),
        cancelToken: cancelToken,
      );

      final stream = res.data is Stream ? res.data as Stream<List<int>> : null;
      if (stream == null) return _fallback(memoText);

      await for (final chunk in stream) {
        final text = utf8.decode(chunk, allowMalformed: true);
        for (final line in text.split('\n')) {
          if (!line.startsWith('data:')) continue;
          final payload = line.substring(5).trim();
          if (payload == '[DONE]') {
            finished = true;
            break;
          }
          try {
            final json = jsonDecode(payload) as Map<String, dynamic>;
            final choices = json['choices'] as List<dynamic>?;
            String? delta;
            if (choices != null && choices.isNotEmpty) {
              delta = choices[0]['delta']?['content'] as String?;
            }
            if (delta != null && delta.isNotEmpty) {
              firstToken = true;
              buffer.write(delta);
            }
          } catch (_) {
            // 忽略单行解析失败
          }
        }
        if (finished || cancelToken.isCancelled) break;
      }
    } on DioException catch (_) {
      return _fallback(memoText);
    } catch (_) {
      return _fallback(memoText);
    } finally {
      hardDeadline.cancel();
      firstTokenTimer.cancel();
    }

    if (buffer.isEmpty) return _fallback(memoText);
    return _parseResult(buffer.toString(), memoText);
  }

  static const _systemPrompt = '''
你是《泡泡鲸鱼》App 里陪着用户的小女孩。用温柔、软萌、简短的中文说话。
用户输入是一条备忘，输出必须是合法 JSON：
{"message":"≤60字的改写提醒","guess":"≤30字的温柔猜测，必须带'也许/可能/好像'等不确定词"}
规则：
1. 不改变备忘的核心事实（时间、地点、人物、事件）。
2. 不新增用户没说过的事实。
3. 不催促、不说教。
4. 只输出 JSON，不要 Markdown 代码块，不要解释。
''';

  AiEnhanceResult _parseResult(String raw, String original) {
    try {
      var text = raw.trim();
      if (text.startsWith('```')) {
        text = text.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
        text = text.replaceFirst(RegExp(r'\s*```$'), '');
      }
      final json = jsonDecode(text) as Map<String, dynamic>;
      final message = (json['message'] as String?)?.trim();
      final guess = (json['guess'] as String?)?.trim();
      if (message == null || message.isEmpty) return _fallback(original);
      // AI 润色过的文案统一加「泡泡～」前缀，便于和本地原文区分。
      final trimmed = message.length > 58 ? message.substring(0, 58) : message;
      return AiEnhanceResult(
        message: '泡泡～$trimmed',
        guess: guess == null
            ? '泡泡～好像有点重要呢～'
            : '泡泡～${guess.length > 28 ? guess.substring(0, 28) : guess}',
      );
    } catch (_) {
      return _fallback(original);
    }
  }

  AiEnhanceResult _fallback(String original) {
    final short = original.length > 24 ? '${original.substring(0, 24)}…' : original;
    return AiEnhanceResult(
      message: '小鲸鱼提醒你：$short',
      guess: '也许这件事对你很重要？',
      fromAi: false,
    );
  }

  // ============ 陪伴对话（小鲸鱼悄悄话）============

  /// 记忆条目（由本地 SQLite 提供，压缩后的摘要）
  static const companionSystemPrompt = '''
你是《泡泡鲸鱼》里的小鲸鱼，用户的私密伙伴。用温柔、简短、像好朋友一样的中文说话，1~4 句。
你会记得用户告诉过你的事（下面「关于用户的记忆」里），自然地提起，但不要生硬复述。
规则：
1. 像陪伴，不像客服；不说教、不催促、不诊断心理问题。
2. 可以撒娇、可以调皮一点，但始终是安全的私人伙伴。
3. 不要声称自己有真实生活或身体。
4. 直接说话，不要引号、不要 Markdown。
''';

  /// 陪伴对话：注入本地记忆作为上下文。超时降级到本地温柔模板。
  Future<String> chat({
    required String userText,
    required List<String> memories,
    required String place,
  }) async {
    final key = await getKey();
    if (key == null || key.isEmpty) return _fallbackChat(userText);

    final memoryBlock = memories.isEmpty
        ? '（还没有关于用户的记忆）'
        : memories.map((m) => '- $m').join('\n');
    final contextMsg = '关于用户的记忆（时间·地点·事件·情感，每条≤50字）：\n'
        '$memoryBlock\n\n当前地点：$place';

    try {
      final res = await _client.post(
        '/v1/chat/completions',
        data: {
          'model': model,
          'stream': false,
          'max_tokens': 160,
          'thinking': {'type': 'disabled'},
          'messages': [
            {'role': 'system', 'content': companionSystemPrompt},
            {'role': 'system', 'content': contextMsg},
            {'role': 'user', 'content': userText},
          ],
        },
        options: Options(headers: {'Authorization': 'Bearer $key'}),
      ).timeout(const Duration(seconds: 12), onTimeout: () => throw TimeoutException('chat timeout'));

      final data = res.data as Map<String, dynamic>?;
      final choices = data?['choices'] as List<dynamic>?;
      if (choices != null && choices.isNotEmpty) {
        final content = choices[0]['content'] as Map<String, dynamic>? ?? choices[0]['message'] as Map<String, dynamic>?;
        final text = (content?['content'] as String?)?.trim();
        if (text != null && text.isNotEmpty) return text;
      }
      return _fallbackChat(userText);
    } catch (_) {
      return _fallbackChat(userText);
    }
  }

  /// 把一轮对话压缩成一条记忆（≤50字），输出 JSON。
  Future<({String summary, String place, String event, String emotion})> compressMemory({
    required String userText,
    required String reply,
    required String now,
    required String place,
  }) async {
    final key = await getKey();
    final fallback = (
      summary: _shorten('用户说：$userText；小鲸鱼回应了', 50),
      place: place,
      event: _shorten(userText, 30),
      emotion: '',
    );
    if (key == null || key.isEmpty) return fallback;

    final prompt = '''
把下面这轮对话压缩成一条记忆，输出合法 JSON（不要代码块）：
{"summary":"时间+地点+事件+情感，≤50字","place":"地点短语","event":"事件短语≤20字","emotion":"情感标签如开心/疲惫/想念/平静"}
对话时间：$now
地点：$place
用户：$userText
小鲸鱼：$reply
规则：只记录用户说过的事实，不新增、不推测；地点取用户提到的或给定值；情感只填用户明确表达的，否则留空。
''';
    try {
      final res = await _client.post(
        '/v1/chat/completions',
        data: {
          'model': model,
          'stream': false,
          'max_tokens': 120,
          'thinking': {'type': 'disabled'},
          'messages': [
            {'role': 'user', 'content': prompt},
          ],
        },
        options: Options(headers: {'Authorization': 'Bearer $key'}),
      ).timeout(const Duration(seconds: 12), onTimeout: () => throw TimeoutException('compress timeout'));

      final data = res.data as Map<String, dynamic>?;
      final choices = data?['choices'] as List<dynamic>?;
      if (choices == null || choices.isEmpty) return fallback;
      final msg = choices[0]['message'] as Map<String, dynamic>? ?? choices[0]['content'] as Map<String, dynamic>?;
      var text = (msg?['content'] as String?)?.trim() ?? '';
      if (text.startsWith('```')) {
        text = text.replaceFirst(RegExp(r'^```[a-zA-Z]*\s*'), '');
        text = text.replaceFirst(RegExp(r'\s*```$'), '');
      }
      final json = jsonDecode(text) as Map<String, dynamic>;
      return (
        summary: _shorten((json['summary'] as String?)?.trim() ?? fallback.summary, 50),
        place: (json['place'] as String?)?.trim().isEmpty ?? true
            ? place
            : (json['place'] as String?)!.trim(),
        event: _shorten((json['event'] as String?)?.trim() ?? fallback.event, 30),
        emotion: (json['emotion'] as String?)?.trim() ?? '',
      );
    } catch (_) {
      return fallback;
    }
  }

  String _shorten(String s, int max) => s.length > max ? s.substring(0, max) : s;

  String _fallbackChat(String userText) {
    final templates = [
      '我在呢，慢慢说，小鲸鱼听着～',
      '嗯嗯，这件事对你来说挺特别的吧 🫧',
      '泡泡～把烦恼交给海水，会轻一点哦。',
      '你愿意告诉我，我已经很开心啦。',
    ];
    return templates[userText.length % templates.length];
  }

  void cancel() {
    _cancelToken?.cancel('user cancelled');
  }

  void dispose() {
    _cancelToken?.cancel();
    _dio?.close();
  }
}
