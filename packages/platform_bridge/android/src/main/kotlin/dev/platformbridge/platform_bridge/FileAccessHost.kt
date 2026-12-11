package dev.platformbridge.platform_bridge

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import io.flutter.plugin.common.PluginRegistry
import java.io.ByteArrayOutputStream
import java.io.File
import java.util.concurrent.Executors
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
import kotlinx.coroutines.CancellableContinuation
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext

/**
 * Lưu, chọn tệp qua Android Storage Access Framework (ACTION_CREATE_DOCUMENT / ACTION_OPEN_DOCUMENT), không cần
 * quyền bộ nhớ (chuyển từ BackupFileChannel của app, refactor-plan PR 4a). Ghi, đọc tệp chạy trên luồng nền.
 */
class FileAccessHost(private val activity: Activity) : FileAccessApi, PluginRegistry.ActivityResultListener {
    companion object {
        // Giữ nguyên mã yêu cầu của bản trước.
        private const val REQ_SAVE = 7101
        private const val REQ_PICK = 7102
    }

    private val io = Executors.newSingleThreadExecutor()
    private val ioDispatcher = io.asCoroutineDispatcher()
    private var pendingSave: CancellableContinuation<Uri?>? = null
    private var pendingPick: CancellableContinuation<Uri?>? = null

    override suspend fun saveFile(suggestedName: String, mimeType: String, bytes: ByteArray): String? {
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, suggestedName)
        }
        val uri = awaitDocument(intent, REQ_SAVE) ?: return null
        return withContext(ioDispatcher) {
            try {
                activity.contentResolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: throw IllegalStateException("open")
                queryDisplayName(uri) ?: suggestedName
            } catch (e: Exception) {
                throw FlutterError("write_failed", e.message)
            }
        }
    }

    override suspend fun saveFileFromPath(suggestedName: String, mimeType: String, sourcePath: String): String? {
        val source = File(sourcePath)
        if (!source.isFile || !isInAppDir(source)) throw FlutterError("write_failed", "source")
        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = mimeType
            putExtra(Intent.EXTRA_TITLE, suggestedName)
        }
        val uri = awaitDocument(intent, REQ_SAVE) ?: return null
        return withContext(ioDispatcher) {
            try {
                activity.contentResolver.openOutputStream(uri)?.use { out ->
                    source.inputStream().use { input -> input.copyTo(out, 64 * 1024) }
                    out.flush()
                } ?: throw IllegalStateException("open")
                queryDisplayName(uri) ?: suggestedName
            } catch (e: Exception) {
                throw FlutterError("write_failed", e.message)
            }
        }
    }

    /** Chỉ chép tệp trong thư mục riêng của app (cache, files, no_backup): không cho đường dẫn đi ra ngoài qua `..`, link. */
    private fun isInAppDir(file: File): Boolean {
        val path = file.canonicalPath
        return listOfNotNull(activity.cacheDir, activity.filesDir, activity.noBackupFilesDir).any { dir ->
            val root = dir.canonicalPath
            path.startsWith(root + File.separator)
        }
    }

    override suspend fun pickFile(maxBytes: Long): PbPickedFile? {
        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
            addCategory(Intent.CATEGORY_OPENABLE)
            type = "*/*"
        }
        val uri = awaitDocument(intent, REQ_PICK) ?: return null
        return withContext(ioDispatcher) {
            try {
                val bytes = activity.contentResolver.openInputStream(uri)?.use { stream ->
                    val out = ByteArrayOutputStream()
                    val buf = ByteArray(16 * 1024)
                    var total = 0
                    while (true) {
                        val n = stream.read(buf)
                        if (n < 0) break
                        total += n
                        if (total > maxBytes) throw IllegalStateException("too_large")
                        out.write(buf, 0, n)
                    }
                    out.toByteArray()
                } ?: throw IllegalStateException("open")
                PbPickedFile(queryDisplayName(uri) ?: uri.lastPathSegment ?: "file", bytes)
            } catch (e: Exception) {
                throw FlutterError("read_failed", e.message)
            }
        }
    }

    /** Mở bộ chọn và chờ kết quả; null khi người dùng hủy. Mỗi lúc chỉ một bộ chọn. */
    private suspend fun awaitDocument(intent: Intent, requestCode: Int): Uri? {
        if (pendingSave != null || pendingPick != null) throw FlutterError("busy")
        return suspendCancellableCoroutine { cont ->
            if (requestCode == REQ_SAVE) pendingSave = cont else pendingPick = cont
            cont.invokeOnCancellation { clear(requestCode) }
            try {
                @Suppress("DEPRECATION")
                activity.startActivityForResult(intent, requestCode)
            } catch (_: ActivityNotFoundException) {
                clear(requestCode)
                cont.resumeWithException(FlutterError("no_file_picker"))
            }
        }
    }

    private fun clear(requestCode: Int) {
        if (requestCode == REQ_SAVE) pendingSave = null else pendingPick = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?): Boolean {
        val cont = when (requestCode) {
            REQ_SAVE -> pendingSave
            REQ_PICK -> pendingPick
            else -> return false
        }
        clear(requestCode)
        val uri = if (resultCode == Activity.RESULT_OK) data?.data else null
        if (cont != null && cont.isActive) cont.resume(uri)
        return true
    }

    private fun queryDisplayName(uri: Uri): String? = try {
        activity.contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { cursor ->
            if (cursor.moveToFirst()) {
                val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                if (idx >= 0) cursor.getString(idx) else null
            } else {
                null
            }
        } ?: uri.lastPathSegment
    } catch (_: Exception) {
        uri.lastPathSegment
    }

    fun dispose() {
        pendingSave?.cancel()
        pendingPick?.cancel()
        pendingSave = null
        pendingPick = null
        io.shutdownNow()
    }
}
