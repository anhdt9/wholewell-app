package vn.wholewell.app

import android.app.Notification
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.media.AudioAttributes
import android.os.Build
import android.os.IBinder
import android.os.PowerManager
import android.util.Log

/**
 * Đọc to lời nhắc khi chuông kêu (đặc tả doc-to-nhac-uong, ADR 0017). Dịch vụ nền loại `mediaPlayback` vì từ Android 17
 * app không hiện trên màn hình mà không có dịch vụ thì bị tắt tiếng. Dùng chính thông báo nhắc uống, tự tắt khi đọc xong
 * hoặc sau [TIMEOUT_MILLIS]; thông báo ở lại. Mọi hàm gọi trên luồng chính.
 */
class ReminderSpeechService : Service() {
    companion object {
        const val ACTION_STOP = "vn.wholewell.app.ACTION_SPEECH_STOP"
        private const val TAG = "ReminderSpeech"
        private const val EXTRA_ID = "id"
        private const val EXTRA_NOTIFICATION = "notification"
        private const val EXTRA_SCRIPT = "script"

        /** Chờ tiếng thông báo kêu xong. */
        private const val DELAY_MILLIS = 1500L
        private const val TIMEOUT_MILLIS = 60_000L

        private var current: ReminderSpeechService? = null

        /** Đọc [script], dịch vụ gắn với thông báo [id] đang hiện. Máy không cho chạy thì thôi: thông báo vẫn còn. */
        fun start(ctx: Context, id: Int, notification: Notification.Builder, script: List<SpeechPart>) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                notification.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
            }
            try {
                ctx.startForegroundService(
                    Intent(ctx, ReminderSpeechService::class.java)
                        .putExtra(EXTRA_ID, id)
                        .putExtra(EXTRA_NOTIFICATION, notification.build())
                        .putExtra(EXTRA_SCRIPT, ReminderSpeech.encode(script)),
                )
            } catch (e: Exception) {
                // Không ghi chữ đang đọc: có tên sản phẩm.
                Log.w(TAG, "cannot start: ${e.javaClass.simpleName}")
            }
        }

        /**
         * Dừng đọc; có [id] thì chỉ khi đang đọc thông báo đó. [removeNotice]: bỏ luôn thông báo, khi sắp đóng nó (tách ra
         * rồi mới đóng thì Android có thể hiện và kêu lại, thấy trên Android 16 ngày 02/01/2027).
         */
        fun stop(id: Int? = null, removeNotice: Boolean = false) {
            val s = current ?: return
            if (id == null || id == s.id) s.finish(if (removeNotice) STOP_FOREGROUND_REMOVE else STOP_FOREGROUND_DETACH)
        }

        /** Gạt thông báo [id] khi đang đọc. */
        fun stopIntent(ctx: Context, id: Int): PendingIntent = PendingIntent.getBroadcast(
            ctx,
            id,
            Intent(ctx, ReminderReceiver::class.java).setAction(ACTION_STOP).putExtra(EXTRA_ID, id),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        fun onStopIntent(intent: Intent) = stop(intent.getIntExtra(EXTRA_ID, -1), removeNotice = true)
    }

    private var id = 0
    private var speaker: ReminderSpeaker? = null
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val notification = intent?.notification()
        val script = ReminderSpeech.decode(intent?.getStringExtra(EXTRA_SCRIPT))
        if (notification == null || script.isEmpty()) {
            finish()
            return START_NOT_STICKY
        }
        // Lần nhắc khác tới khi đang đọc: thôi câu cũ (thông báo cũ ở lại), đọc câu mới.
        speaker?.let {
            speaker = null
            it.stop()
            stopForeground(STOP_FOREGROUND_DETACH)
        }
        current = this
        id = intent.getIntExtra(EXTRA_ID, 0)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(id, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PLAYBACK)
            } else {
                startForeground(id, notification)
            }
        } catch (e: Exception) {
            Log.w(TAG, "cannot go foreground: ${e.javaClass.simpleName}")
            finish()
            return START_NOT_STICKY
        }
        if (wakeLock == null) {
            // Màn hình tắt: giữ máy thức trong lúc chờ tiếng thông báo và chuyển giọng.
            wakeLock = getSystemService(PowerManager::class.java)
                .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "wholewell:reminder-speech")
                .apply { setReferenceCounted(false) }
        }
        wakeLock?.acquire(TIMEOUT_MILLIS + DELAY_MILLIS)
        val s = ReminderSpeaker(this, AudioAttributes.USAGE_NOTIFICATION)
        speaker = s
        s.start(script, DELAY_MILLIS, TIMEOUT_MILLIS) { ok ->
            if (!ok) Log.w(TAG, "speech failed")
            if (speaker === s) finish()
        }
        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    private fun Intent.notification(): Notification? = getParcelableExtra(EXTRA_NOTIFICATION)

    /** Mặc định để thông báo ở lại, bỏ gắn với dịch vụ. */
    private fun finish(mode: Int = STOP_FOREGROUND_DETACH) {
        if (current === this) current = null
        val s = speaker
        speaker = null
        s?.stop()
        wakeLock?.let { if (it.isHeld) it.release() }
        stopForeground(mode)
        stopSelf()
    }

    override fun onDestroy() {
        if (current === this) current = null
        speaker?.stop()
        speaker = null
        super.onDestroy()
    }
}
