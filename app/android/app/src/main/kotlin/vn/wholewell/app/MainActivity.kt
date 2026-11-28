package vn.wholewell.app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var genAiExtractor: LabelGenAiExtractor? = null
    private var reminderScheduler: ReminderScheduler? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val extractor = LabelGenAiExtractor()
        genAiExtractor = extractor
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, LabelGenAiExtractor.CHANNEL)
            .setMethodCallHandler(extractor)
        val notifChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ReminderScheduler.CHANNEL_NAME)
        val scheduler = ReminderScheduler(applicationContext, this, notifChannel)
        reminderScheduler = scheduler
        notifChannel.setMethodCallHandler(scheduler)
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
        genAiExtractor?.dispose()
        genAiExtractor = null
        reminderScheduler = null
        super.onDestroy()
    }
}
