package vn.wholewell.app

import android.content.Context
import android.content.pm.PackageManager
import android.os.Build

/** Phiên bản app và Android cho đầu tệp nhật ký lỗi khi xuất (đặc tả error-log-export). Không đọc định danh máy. */
class AppInfoHost(private val context: Context) : AppInfoHostApi {
    override fun appInfo(): PbAppInfo {
        val pm = context.packageManager
        val info = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            pm.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(0))
        } else {
            @Suppress("DEPRECATION")
            pm.getPackageInfo(context.packageName, 0)
        }
        return PbAppInfo(
            versionName = info.versionName ?: "",
            versionCode = info.longVersionCode,
            osRelease = Build.VERSION.RELEASE ?: "",
            sdkInt = Build.VERSION.SDK_INT.toLong(),
        )
    }
}
