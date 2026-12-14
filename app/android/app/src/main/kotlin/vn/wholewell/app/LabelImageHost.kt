package vn.wholewell.app

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapRegionDecoder
import android.graphics.Matrix
import android.graphics.Rect
import android.media.ExifInterface
import android.os.Build
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.io.File
import java.io.FileOutputStream
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Cắt vùng bảng của ảnh nhãn và phóng để ML Kit đọc chữ lần hai (đặc tả label-reading-accuracy, mục 1).
 *
 * Tọa độ vào là của ảnh đã xoay theo EXIF (ML Kit đọc tệp theo EXIF). Chỉ giải mã vùng cần cắt (BitmapRegionDecoder),
 * không giải mã cả ảnh. Chạy ngoài luồng giao diện.
 */
class LabelImageHost : LabelImageHostApi {
    override suspend fun cropForOcr(
        path: String,
        left: Double,
        top: Double,
        right: Double,
        bottom: Double,
        scale: Double,
        maxSide: Long,
        outPath: String,
    ): Boolean = withContext(Dispatchers.Default) {
        try {
            crop(path, left, top, right, bottom, scale, maxSide.toInt(), outPath)
        } catch (e: OutOfMemoryError) {
            false
        } catch (e: Exception) {
            false
        }
    }

    private fun crop(
        path: String,
        left: Double,
        top: Double,
        right: Double,
        bottom: Double,
        scale: Double,
        maxSide: Int,
        outPath: String,
    ): Boolean {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        val rawW = bounds.outWidth
        val rawH = bounds.outHeight
        if (rawW <= 0 || rawH <= 0) return false
        val rotation = when (ExifInterface(path).getAttributeInt(ExifInterface.TAG_ORIENTATION, ExifInterface.ORIENTATION_NORMAL)) {
            ExifInterface.ORIENTATION_NORMAL, ExifInterface.ORIENTATION_UNDEFINED -> 0
            ExifInterface.ORIENTATION_ROTATE_90 -> 90
            ExifInterface.ORIENTATION_ROTATE_180 -> 180
            ExifInterface.ORIENTATION_ROTATE_270 -> 270
            else -> return false // Ảnh lật gương: hiếm, bỏ lần đọc thứ hai.
        }
        val upW = if (rotation % 180 == 0) rawW else rawH
        val upH = if (rotation % 180 == 0) rawH else rawW
        val l = left.coerceIn(0.0, upW.toDouble())
        val t = top.coerceIn(0.0, upH.toDouble())
        val r = right.coerceIn(0.0, upW.toDouble())
        val b = bottom.coerceIn(0.0, upH.toDouble())
        val w = r - l
        val h = b - t
        if (w < 20 || h < 20) return false
        val k = min(scale, maxSide / max(w, h))
        // Vùng gần bằng cả ảnh mà không phóng: đọc lại cũng như lần đầu.
        if (w * h > 0.85 * upW * upH && k <= 1.1) return false

        // Hộp trên ảnh đã xoay -> hộp trên ảnh gốc trong tệp.
        val raw = when (rotation) {
            90 -> Rect(t.toInt(), (rawH - r).toInt(), b.roundToInt(), (rawH - l).roundToInt())
            180 -> Rect((rawW - r).toInt(), (rawH - b).toInt(), (rawW - l).roundToInt(), (rawH - t).roundToInt())
            270 -> Rect((rawW - b).toInt(), l.toInt(), (rawW - t).roundToInt(), r.roundToInt())
            else -> Rect(l.toInt(), t.toInt(), r.roundToInt(), b.roundToInt())
        }
        raw.intersect(0, 0, rawW, rawH)
        if (raw.width() < 20 || raw.height() < 20) return false

        var sample = 1
        while (k * sample * 2 <= 1.0) sample *= 2
        val decoder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            BitmapRegionDecoder.newInstance(path)
        } else {
            @Suppress("DEPRECATION")
            BitmapRegionDecoder.newInstance(path, false)
        } ?: return false
        val region = try {
            decoder.decodeRegion(raw, BitmapFactory.Options().apply { inSampleSize = sample })
        } finally {
            decoder.recycle()
        } ?: return false
        val m = Matrix().apply {
            val s = (k * sample).toFloat()
            postScale(s, s)
            if (rotation != 0) postRotate(rotation.toFloat())
        }
        val out = Bitmap.createBitmap(region, 0, 0, region.width, region.height, m, true)
        if (out !== region) region.recycle()
        try {
            val file = File(outPath)
            FileOutputStream(file).use { out.compress(Bitmap.CompressFormat.JPEG, 92, it) }
        } finally {
            out.recycle()
        }
        return true
    }
}
