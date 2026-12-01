package com.bubblewhale.app

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.ComponentName
import android.content.ContentUris
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import android.provider.MediaStore
import android.support.v4.media.MediaMetadataCompat
import android.support.v4.media.session.MediaSessionCompat
import android.support.v4.media.session.PlaybackStateCompat
import androidx.core.app.NotificationCompat
import androidx.media.app.NotificationCompat as MediaNotificationCompat
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.embedding.android.FlutterActivity
import java.io.File
import java.nio.ByteBuffer
import java.nio.charset.Charset
import java.nio.charset.CodingErrorAction

class MainActivity : FlutterActivity() {
    private val channel = "com.bubblewhale.app/downloads"
    private val novelChannel = "com.bubblewhale.app/novel"
    private val mediaChannelId = "com.bubblewhale.app/media"
    private val notificationChannelId = "bubblewhale_media"
    private val notificationId = 1001
    private val mediaActionFilter = "com.bubblewhale.app.MEDIA_ACTION"

    private var mediaChannel: MethodChannel? = null
    private var mediaSession: MediaSessionCompat? = null
    private var lastTitle = ""
    private var lastArtist = ""
    private var lastPlaying = false
    private var lastPositionMs = 0L
    private var lastDurationMs = 0L

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel)
            .setMethodCallHandler { call, result -> handle(call, result) }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, novelChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    // 参数 src: 已复制到私有目录的原始文件路径；dst: 解码后 UTF-8 文本输出路径。
                    // 返回检测到的编码名，解码结果写入 dst（避免大文本经 MethodChannel 传输）。
                    "decodeNovel" -> {
                        val src = call.argument<String>("src")
                        val dst = call.argument<String>("dst")
                        if (src == null || dst == null) {
                            result.error("ARG", "missing src/dst", null)
                        } else {
                            result.success(decodeNovel(src, dst))
                        }
                    }
                    else -> result.notImplemented()
                }
            }
        // 媒体通知卡片：Flutter 播放状态 → 系统媒体通知；按钮事件 → Flutter。
        mediaChannel =
            MethodChannel(flutterEngine.dartExecutor.binaryMessenger, mediaChannelId)
        // 关键：把 channel 交给清单注册的接收器桥接，Activity 重建后按钮仍可用。
        MediaActionBridge.attach(mediaChannel)
        mediaChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "show" -> {
                    lastTitle = call.argument<String>("title") ?: ""
                    lastArtist = call.argument<String>("artist") ?: ""
                    lastPlaying = call.argument<Boolean>("playing") ?: false
                    lastPositionMs = 0
                    lastDurationMs = 0
                    showMediaNotification()
                    result.success(null)
                }
                "update" -> {
                    lastPlaying = call.argument<Boolean>("playing") ?: false
                    showMediaNotification()
                    result.success(null)
                }
                // 播放进度/总时长：每秒由 Dart 推送，写进 MediaSession 供媒体卡片显示时间。
                "progress" -> {
                    val pos = (call.argument<Number>("positionMs")?.toLong() ?: 0L).coerceAtLeast(0)
                    val dur = (call.argument<Number>("durationMs")?.toLong() ?: 0L).coerceAtLeast(0)
                    val durationChanged = dur != lastDurationMs
                    lastPositionMs = pos
                    lastDurationMs = dur
                    mediaSession?.let { syncSessionState(it) }
                    if (durationChanged) showMediaNotification()
                    result.success(null)
                }
                "hide" -> {
                    val nm =
                        getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
                    nm.cancel(notificationId)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        // 接收器在 Manifest 注册，不随 Activity 销毁；这里只释放 MediaSession。
        mediaSession?.release()
        mediaSession = null
        super.onDestroy()
    }

    private fun pending(type: String): PendingIntent {
        val intent = Intent(mediaActionFilter)
            .setComponent(ComponentName(this, MediaActionReceiver::class.java))
            .setPackage(packageName)
            .putExtra("type", type)
        return PendingIntent.getBroadcast(
            this, type.hashCode(), intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
    }

    private fun playbackActions() = PlaybackStateCompat.ACTION_PLAY or
            PlaybackStateCompat.ACTION_PAUSE or
            PlaybackStateCompat.ACTION_PLAY_PAUSE or
            PlaybackStateCompat.ACTION_SKIP_TO_NEXT or
            PlaybackStateCompat.ACTION_SKIP_TO_PREVIOUS

    private var cachedCover: Bitmap? = null

    private fun coverBitmap(): Bitmap {
        if (cachedCover == null) {
            cachedCover = BitmapFactory.decodeResource(resources, R.drawable.media_cover)
        }
        return cachedCover!!
    }

    /// 把歌名/歌手/总时长/播放状态/当前进度写进 MediaSession，
    /// 系统媒体卡片据此渲染时间轴（解决一直 00:00 的问题）。
    private fun syncSessionState(session: MediaSessionCompat) {
        session.setMetadata(
            MediaMetadataCompat.Builder()
                .putString(MediaMetadataCompat.METADATA_KEY_TITLE, lastTitle)
                .putString(MediaMetadataCompat.METADATA_KEY_ARTIST, lastArtist)
                .putLong(MediaMetadataCompat.METADATA_KEY_DURATION, lastDurationMs)
                .putBitmap(MediaMetadataCompat.METADATA_KEY_ALBUM_ART, coverBitmap())
                .build()
        )
        session.setPlaybackState(
            PlaybackStateCompat.Builder()
                .setActions(playbackActions())
                .setState(
                    if (lastPlaying) PlaybackStateCompat.STATE_PLAYING
                    else PlaybackStateCompat.STATE_PAUSED,
                    lastPositionMs,
                    1f
                )
                .build()
        )
    }

    /// 构建/更新 MediaStyle 通知：APP 风格封面（小鲸鱼）+ 上一首/播放暂停/下一首。
    /// Android 11+ 会自动出现在下拉快捷区和锁屏的媒体控制卡片里。
    private fun showMediaNotification() {
        try {
            ensureMediaSession()
            val session = mediaSession!!
            val cover = coverBitmap()
            syncSessionState(session)

            val nm =
                getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if (Build.VERSION.SDK_INT >= 26) {
                nm.createNotificationChannel(
                    NotificationChannel(
                        notificationChannelId, "音乐播放",
                        NotificationManager.IMPORTANCE_LOW
                    )
                )
            }

            val toggleIcon =
                if (lastPlaying) android.R.drawable.ic_media_pause
                else android.R.drawable.ic_media_play
            val builder = NotificationCompat.Builder(this, notificationChannelId)
                .setSmallIcon(android.R.drawable.ic_media_play)
                .setLargeIcon(cover)
                .setContentTitle(lastTitle)
                .setContentText(lastArtist)
                .setOngoing(lastPlaying)
                .setOnlyAlertOnce(true)
                .setVisibility(NotificationCompat.VISIBILITY_PUBLIC)
                .addAction(android.R.drawable.ic_media_previous, "上一首", pending("prev"))
                .addAction(toggleIcon, if (lastPlaying) "暂停" else "播放", pending("toggle"))
                .addAction(android.R.drawable.ic_media_next, "下一首", pending("next"))
                .setStyle(
                    MediaNotificationCompat.MediaStyle()
                        .setMediaSession(session.sessionToken)
                        .setShowActionsInCompactView(0, 1, 2)
                )
            nm.notify(notificationId, builder.build())
        } catch (_: Exception) {
            // 通知失败不影响播放本身
        }
    }

    private fun ensureMediaSession() {
        if (mediaSession != null) return
        mediaSession = MediaSessionCompat(this, "BubbleWhaleMedia").apply {
            // 让系统快捷设置/锁屏的媒体控制卡片也能把按钮事件送进来。
            setFlags(MediaSessionCompat.FLAG_HANDLES_MEDIA_BUTTONS or
                    MediaSessionCompat.FLAG_HANDLES_TRANSPORT_CONTROLS)
            isActive = true
            setCallback(object : MediaSessionCompat.Callback() {
                override fun onPlay() = MediaActionBridge.dispatch("toggle")
                override fun onPause() = MediaActionBridge.dispatch("toggle")
                override fun onStop() = MediaActionBridge.dispatch("toggle")
                override fun onSkipToNext() = MediaActionBridge.dispatch("next")
                override fun onSkipToPrevious() = MediaActionBridge.dispatch("prev")
            })
        }
    }

    private fun handle(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "scanAudio" -> result.success(scanAudio())
            else -> result.notImplemented()
        }
    }

    /**
     * 智能解码中文小说 TXT：BOM 优先 → 严格 UTF-8 校验 → 回退 GB18030（兼容 GBK/GB2312）。
     * 将解码后的文本以 UTF-8 写入 dst，返回编码名。
     */
    private fun decodeNovel(src: String, dst: String): String {
        val bytes = File(src).readBytes()
        var encoding = "UTF-8"
        val charset: Charset

        // 1) BOM 检测
        if (bytes.size >= 3 && (bytes[0].toInt() and 0xFF) == 0xEF &&
            (bytes[1].toInt() and 0xFF) == 0xBB && (bytes[2].toInt() and 0xFF) == 0xBF) {
            charset = Charsets.UTF_8
            encoding = "UTF-8 (BOM)"
        } else if (bytes.size >= 2 && (bytes[0].toInt() and 0xFF) == 0xFF &&
            (bytes[1].toInt() and 0xFF) == 0xFE) {
            charset = Charsets.UTF_16LE
            encoding = "UTF-16LE"
        } else if (bytes.size >= 2 && (bytes[0].toInt() and 0xFF) == 0xFE &&
            (bytes[1].toInt() and 0xFF) == 0xFF) {
            charset = Charsets.UTF_16BE
            encoding = "UTF-16BE"
        } else {
            // 2) 严格 UTF-8 校验：出现非法序列则回退 GB18030
            val decoder = Charsets.UTF_8.newDecoder()
                .onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT)
            val valid = try {
                decoder.decode(ByteBuffer.wrap(bytes))
                true
            } catch (_: Exception) {
                false
            }
            if (valid) {
                charset = Charsets.UTF_8
            } else {
                charset = Charset.forName("GB18030")
                encoding = "GB18030"
            }
        }

        val text = String(bytes, charset)
        // 去掉 UTF-16/UTF-8 BOM 字符，避免正文开头出现乱码方块
        val clean = text.removePrefix("\uFEFF")
        File(dst).writeText(clean, Charsets.UTF_8)
        return encoding
    }

    /**
     * 通过 MediaStore 查询公共 Download/Music 目录里的音频文件。
     * 仅返回 data 路径列表；dart 侧负责复制进私有目录与解析元数据。
     * 按修改时间倒序，只取最近 limit 个，避免一次性载入过多。
     */
    private fun scanAudio(): List<Map<String, Any>> {
        val limit = 200
        val out = mutableListOf<Map<String, Any>>()
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.DISPLAY_NAME,
            MediaStore.Audio.Media.DATA,
            MediaStore.Audio.Media.SIZE,
            MediaStore.Audio.Media.DATE_MODIFIED,
            MediaStore.Audio.Media.MIME_TYPE,
            MediaStore.Audio.Media.RELATIVE_PATH,
        )
        // 常见音频扩展名，排除系统提示音等
        val selection = "${MediaStore.Audio.Media.IS_MUSIC} != 0 AND (${MediaStore.Audio.Media.DATA} LIKE ? OR ${MediaStore.Audio.Media.DATA} LIKE ? OR ${MediaStore.Audio.Media.RELATIVE_PATH} LIKE ?)"
        val args = arrayOf("%/Download/%", "%/Music/%", "%Download%")
        val sort = "${MediaStore.Audio.Media.DATE_MODIFIED} DESC"
        try {
            contentResolver.query(collection, projection, selection, args, sort)?.use { cursor ->
                val idIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media._ID)
                val nameIdx = cursor.getColumnIndexOrThrow(MediaStore.Audio.Media.DISPLAY_NAME)
                val dataIdx = cursor.getColumnIndex(MediaStore.Audio.Media.DATA)
                val sizeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.SIZE)
                val mimeIdx = cursor.getColumnIndex(MediaStore.Audio.Media.MIME_TYPE)
                var count = 0
                while (cursor.moveToNext() && count < limit) {
                    val path = if (dataIdx >= 0) cursor.getString(dataIdx) else null
                    if (path.isNullOrEmpty()) continue
                    val id = cursor.getLong(idIdx)
                    val name = if (nameIdx >= 0) cursor.getString(nameIdx) else "audio"
                    val size = if (sizeIdx >= 0) cursor.getLong(sizeIdx) else 0L
                    val mime = if (mimeIdx >= 0) cursor.getString(mimeIdx) else ""
                    val lower = name.lowercase()
                    if (!(lower.endsWith(".mp3") || lower.endsWith(".m4a") ||
                                lower.endsWith(".aac") || lower.endsWith(".flac") ||
                                lower.endsWith(".wav") || lower.endsWith(".ogg") ||
                                mime.startsWith("audio"))) continue
                    out.add(mapOf(
                        "id" to id,
                        "name" to name,
                        "path" to path,
                        "size" to size,
                    ))
                    count++
                }
            }
        } catch (_: Exception) {
            // 查询失败返回空列表，dart 侧提示用户
        }
        return out
    }
}
