package vn.wholewell.app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager

/** Kiểm quyền camera cho khung quét mã vạch; không hỏi quyền (việc hỏi do plugin quét làm lúc mở khung). */
class CameraHost(private val context: Context) : CameraHostApi {
    override fun hasCameraPermission(): Boolean =
        context.checkSelfPermission(Manifest.permission.CAMERA) == PackageManager.PERMISSION_GRANTED
}
