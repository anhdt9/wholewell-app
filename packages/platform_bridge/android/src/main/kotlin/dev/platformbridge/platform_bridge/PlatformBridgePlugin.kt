package dev.platformbridge.platform_bridge

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.BinaryMessenger

/** Cầu nối nền tảng dùng chung (ADR 0009): khóa an toàn, lưu/chọn tệp, mở cài đặt, bảo vệ chữ bí mật trên màn. */
class PlatformBridgePlugin : FlutterPlugin, ActivityAware {
    private var messenger: BinaryMessenger? = null
    private var fileAccess: FileAccessHost? = null
    private var activityBinding: ActivityPluginBinding? = null

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        messenger = binding.binaryMessenger
        SecureKeyApi.setUp(binding.binaryMessenger, SecureKeyHost(binding.applicationContext))
        SystemSettingsApi.setUp(binding.binaryMessenger, SettingsHost(binding.applicationContext))
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        SecureKeyApi.setUp(binding.binaryMessenger, null)
        SystemSettingsApi.setUp(binding.binaryMessenger, null)
        messenger = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        val host = FileAccessHost(binding.activity)
        fileAccess = host
        activityBinding = binding
        binding.addActivityResultListener(host)
        messenger?.let {
            FileAccessApi.setUp(it, host)
            ScreenPrivacyApi.setUp(it, ScreenPrivacyHost(binding.activity))
        }
    }

    override fun onDetachedFromActivity() {
        fileAccess?.let { activityBinding?.removeActivityResultListener(it) }
        messenger?.let {
            FileAccessApi.setUp(it, null)
            ScreenPrivacyApi.setUp(it, null)
        }
        fileAccess?.dispose()
        fileAccess = null
        activityBinding = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = onAttachedToActivity(binding)

    override fun onDetachedFromActivityForConfigChanges() = onDetachedFromActivity()
}

private class SettingsHost(private val context: Context) : SystemSettingsApi {
    override fun openAppSettings() {
        val intent = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS).apply {
            data = Uri.fromParts("package", context.packageName, null)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        context.startActivity(intent)
    }

    override fun openWebPage(url: String): Boolean {
        val uri = Uri.parse(url)
        if (uri.scheme != "https" || uri.host.isNullOrEmpty()) return false
        val intent = Intent(Intent.ACTION_VIEW, uri).apply {
            addCategory(Intent.CATEGORY_BROWSABLE)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        }
        return try {
            context.startActivity(intent)
            true
        } catch (e: ActivityNotFoundException) {
            false
        }
    }
}
