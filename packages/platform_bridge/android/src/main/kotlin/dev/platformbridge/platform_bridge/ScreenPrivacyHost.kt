package dev.platformbridge.platform_bridge

import android.app.Activity
import android.content.ClipData
import android.content.ClipDescription
import android.content.ClipboardManager
import android.os.Build
import android.os.PersistableBundle
import android.view.WindowManager

/** Chặn chụp màn hình khi đang hiện chữ bí mật; chép chữ bí mật có đánh dấu nhạy cảm. Gọi trên luồng chính. */
internal class ScreenPrivacyHost(private val activity: Activity) : ScreenPrivacyApi {
    override fun setSecureScreen(secure: Boolean) {
        val window = activity.window ?: return
        if (secure) {
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }

    override fun copySensitiveText(text: String) {
        val clipboard = activity.getSystemService(ClipboardManager::class.java)
            ?: throw FlutterError("no_clipboard", null)
        val clip = ClipData.newPlainText("", text)
        clip.description.extras = PersistableBundle().apply {
            // Hằng số có từ Android 13; bản cũ hơn dùng tên chuỗi (bàn phím, trình quản lý bộ nhớ tạm đọc được).
            val key = if (Build.VERSION.SDK_INT >= 33) ClipDescription.EXTRA_IS_SENSITIVE else LEGACY_SENSITIVE_KEY
            putBoolean(key, true)
        }
        clipboard.setPrimaryClip(clip)
    }

    private companion object {
        const val LEGACY_SENSITIVE_KEY = "android.content.extra.IS_SENSITIVE"
    }
}
