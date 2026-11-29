package vn.wholewell.app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var reminderScheduler: ReminderScheduler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Kênh riêng của app qua Pigeon (pigeons/messages.dart, PR 4b).
        LabelAiHostApi.setUp(messenger, LabelGenAiExtractor())
        val scheduler = ReminderScheduler(applicationContext, this, ReminderFlutterApi(messenger))
        reminderScheduler = scheduler
        ReminderHostApi.setUp(messenger, scheduler)
        scheduler.handleLaunchIntent(intent, deliverOverChannel = false)
        // Khóa CSDL, lưu/chọn tệp, mở cài đặt: plugin platform_bridge (tự đăng ký).
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        reminderScheduler?.handleLaunchIntent(intent, deliverOverChannel = true)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        if (reminderScheduler?.onRequestPermissionsResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        reminderScheduler = null
        super.onDestroy()
    }
}
