package com.bubblewhale.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import io.flutter.plugin.common.MethodChannel

/// 通知卡片按钮 → Flutter 播放服务的桥接。
/// 接收器在 Manifest 注册，即使 Activity 被销毁、通知还在也能收到按钮事件；
/// Flutter 引擎尚未就绪时先缓存动作，attach 后补发，不丢点击。
object MediaActionBridge {
    private var channel: MethodChannel? = null
    private val pending = mutableListOf<String>()

    fun dispatch(type: String) {
        val ch = channel
        if (ch == null) {
            synchronized(pending) { pending.add(type) }
            return
        }
        ch.invokeMethod("onAction", mapOf("type" to type))
    }

    fun attach(channel: MethodChannel?) {
        this.channel = channel
        if (channel == null) return
        synchronized(pending) {
            for (type in pending) {
                channel.invokeMethod("onAction", mapOf("type" to type))
            }
            pending.clear()
        }
    }
}

class MediaActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context?, intent: Intent?) {
        val type = intent?.getStringExtra("type") ?: return
        MediaActionBridge.dispatch(type)
    }
}
