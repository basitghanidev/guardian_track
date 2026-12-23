package com.guardiantrack.guardian_track

import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.EventChannel

object SmsEventBus {
    private val mainHandler = Handler(Looper.getMainLooper())
    @Volatile
    private var eventSink: EventChannel.EventSink? = null

    fun attach(sink: EventChannel.EventSink?) {
        eventSink = sink
    }

    fun emitSmsEvent(sender: String, body: String, timestampMs: Long) {
        val payload = mapOf(
            "sender" to sender,
            "body" to body,
            "timestampMs" to timestampMs,
        )
        mainHandler.post {
            eventSink?.success(payload)
        }
    }
}
