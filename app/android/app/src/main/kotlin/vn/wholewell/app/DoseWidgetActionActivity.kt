package vn.wholewell.app

import android.app.Activity
import android.app.KeyguardManager
import android.content.Intent
import android.os.Build
import android.os.Bundle

/** Không có giao diện. Chỉ quyết định đường ghi tại thời điểm chạm, kể cả khi widget đã vẽ từ lâu. */
class DoseWidgetActionActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        try {
            val mode = DoseWidgetProvider.tapAction(this, intent)
            if (mode == WidgetActionMode.NONE) {
                DoseWidgetProvider.refresh(this)
                return
            }
            if (mode == WidgetActionMode.OPEN_CONFIRM) {
                DoseWidgetProvider.refresh(this)
            }
            if (mode == WidgetActionMode.OPEN_CONFIRM ||
                Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                getSystemService(KeyguardManager::class.java).isKeyguardLocked
            ) {
                startActivity(Intent(this, MainActivity::class.java).apply {
                    flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP
                    putExtras(this@DoseWidgetActionActivity.intent)
                    putExtra(ReminderScheduler.EXTRA_ACTION_KIND, "markTaken")
                })
            } else {
                sendBroadcast(Intent(this, ReminderReceiver::class.java).apply {
                    action = ReminderReceiver.ACTION_WIDGET_LOG
                    addFlags(Intent.FLAG_RECEIVER_FOREGROUND)
                    putExtras(this@DoseWidgetActionActivity.intent)
                })
            }
        } finally {
            finish()
        }
    }
}
