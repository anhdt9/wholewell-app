package vn.wholewell.app

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var reminderScheduler: ReminderScheduler? = null
    private var reminderApi: ReminderFlutterApi? = null
    private var speechHost: SpeechHost? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        // Kênh riêng của app qua Pigeon (pigeons/messages.dart, PR 4b).
        AppInfoHostApi.setUp(messenger, AppInfoHost(applicationContext))
        LabelImageHostApi.setUp(messenger, LabelImageHost())
        CameraHostApi.setUp(messenger, CameraHost(applicationContext))
        // Widget lần uống (đặc tả home-widget).
        HomeWidgetHostApi.setUp(messenger, HomeWidgetHost(applicationContext))
        // Giọng nói chỉ nhận dạng trên máy (đặc tả voice-input).
        val speech = SpeechHost(applicationContext, this, SpeechFlutterApi(messenger))
        speechHost = speech
        SpeechHostApi.setUp(messenger, speech)
        val api = ReminderFlutterApi(messenger)
        val scheduler = ReminderScheduler(applicationContext, this, api)
        reminderScheduler = scheduler
        reminderApi = api
        ReminderHostApi.setUp(messenger, scheduler)
        // Từ giờ yêu cầu ghi từ nút "Đã uống" do app đang chạy lấy.
        ReminderLogRunner.attachApp(api)
        scheduler.handleLaunchIntent(intent, deliverOverChannel = false)
        // Khóa CSDL, lưu/chọn tệp, mở cài đặt: plugin platform_bridge (tự đăng ký).
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        reminderApi?.let { ReminderLogRunner.detachApp(applicationContext, it) }
        reminderApi = null
        speechHost?.dispose()
        speechHost = null
        super.cleanUpFlutterEngine(flutterEngine)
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
        if (speechHost?.onRequestPermissionsResult(requestCode, grantResults) == true) return
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    override fun onDestroy() {
        reminderScheduler = null
        super.onDestroy()
    }
}
