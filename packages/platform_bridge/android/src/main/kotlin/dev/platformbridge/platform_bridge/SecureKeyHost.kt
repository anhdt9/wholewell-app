package dev.platformbridge.platform_bridge

import android.app.KeyguardManager
import android.content.Context
import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyPermanentlyInvalidatedException
import android.security.keystore.KeyProperties
import java.io.File
import java.io.FileOutputStream
import java.security.KeyStore
import java.util.concurrent.Executors
import javax.crypto.AEADBadTagException
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec
import kotlinx.coroutines.asCoroutineDispatcher
import kotlinx.coroutines.withContext

/**
 * Khóa an toàn (chuyển nguyên logic từ DbKeyStore của app, refactor-plan PR 4a; đặc tả encrypted-db, mục Khóa).
 *
 * Khóa 32 byte (tạo ở Dart) được mã hóa bằng một khóa AES-256-GCM trong Android Keystore tạo với
 * setUnlockedDeviceRequired(true): chỉ giải mã được khi máy đã mở khóa (máy không có khóa màn hình mà Keystore không
 * tạo được khóa này thì tạo khóa không ràng buộc, xem [DbKeyRules.retryWithoutUnlockedDeviceRequired]). Bản đã mã hóa nằm trong
 * noBackupFilesDir. Alias và tên tệp do app truyền ([PbKeyStoreConfig]); đổi là mất dữ liệu đã có.
 * Không ghi khóa ra log. Thao tác chạy tuần tự trên một luồng nền chung.
 */
class SecureKeyHost(private val context: Context) : SecureKeyApi {
    companion object {
        private const val KEYSTORE = "AndroidKeyStore"
        private const val TRANSFORMATION = "AES/GCM/NoPadding"
        private const val TAG_BITS = 128

        // Một luồng nền chung cho mọi engine (mở lại app sau nút Back không tạo thêm luồng).
        private val worker = Executors.newSingleThreadExecutor().asCoroutineDispatcher()
    }

    private fun wrappedFile(config: PbKeyStoreConfig) = File(context.noBackupFilesDir, config.fileName)

    private fun keyStore(): KeyStore = KeyStore.getInstance(KEYSTORE).apply { load(null) }

    private fun status(s: String): PbKeyStatus = when (s) {
        "present" -> PbKeyStatus.PRESENT
        "absent" -> PbKeyStatus.ABSENT
        "lost" -> PbKeyStatus.LOST
        else -> PbKeyStatus.UNAVAILABLE
    }

    override suspend fun read(config: PbKeyStoreConfig): PbKeyReadReply = withContext(worker) {
        try {
            readBlocking(config)
        } catch (e: Exception) {
            PbKeyReadReply(PbKeyStatus.UNAVAILABLE)
        }
    }

    override suspend fun create(config: PbKeyStoreConfig, key: ByteArray) = withContext(worker) {
        when {
            key.size != DbKeyRules.KEY_LENGTH -> throw FlutterError("bad_key")
            // Không bao giờ ghi đè khóa đang có.
            wrappedFile(config).exists() -> throw FlutterError("exists")
            else -> try {
                createBlocking(config, key)
            } catch (e: Exception) {
                // Chỉ tên lớp lỗi (không có khóa) để biết vì sao không tạo được.
                throw FlutterError("create_failed", "${e.javaClass.name}: ${e.message} / ${e.cause?.javaClass?.name}: ${e.cause?.message}")
            }
        }
    }

    override suspend fun delete(config: PbKeyStoreConfig) = withContext(worker) {
        try {
            deleteBlocking(config)
        } catch (e: Exception) {
            throw FlutterError("delete_failed")
        }
    }

    override suspend fun isDeviceUnlocked(): Boolean = withContext(worker) { deviceUnlocked() }

    private fun deviceUnlocked(): Boolean {
        val km = context.getSystemService(KeyguardManager::class.java)
        return km != null && !km.isDeviceLocked
    }

    private fun corrupted(): PbKeyReadReply =
        PbKeyReadReply(status(DbKeyRules.classify(true, true, DbKeyRules.Failure.CORRUPTED, deviceUnlocked())))

    private fun readBlocking(config: PbKeyStoreConfig): PbKeyReadReply {
        val f = wrappedFile(config)
        if (!f.exists()) return PbKeyReadReply(status(DbKeyRules.classify(false, false, null)))
        return try {
            val ks = keyStore()
            if (!ks.containsAlias(config.alias)) return PbKeyReadReply(status(DbKeyRules.classify(true, false, null)))
            val secret = ks.getKey(config.alias, null) as SecretKey
            val parts = DbKeyRules.unpack(f.readBytes()) ?: return corrupted()
            val cipher = Cipher.getInstance(TRANSFORMATION)
            cipher.init(Cipher.DECRYPT_MODE, secret, GCMParameterSpec(TAG_BITS, parts.first))
            val plain = cipher.doFinal(parts.second)
            if (plain.size != DbKeyRules.KEY_LENGTH) return corrupted()
            PbKeyReadReply(status(DbKeyRules.classify(true, true, null)), plain)
        } catch (e: KeyPermanentlyInvalidatedException) {
            PbKeyReadReply(status(DbKeyRules.classify(true, true, DbKeyRules.Failure.PERMANENTLY_INVALIDATED)))
        } catch (e: AEADBadTagException) {
            // Nội dung tệp bị đổi: lặp lại y hệt mỗi lần đọc.
            corrupted()
        } catch (e: Exception) {
            PbKeyReadReply(status(DbKeyRules.classify(true, true, DbKeyRules.Failure.OTHER)))
        }
    }

    private fun createBlocking(config: PbKeyStoreConfig, key: ByteArray) {
        val ks = keyStore()
        // Alias còn sót mà không có bản khóa: không còn dữ liệu nào dùng nó.
        if (ks.containsAlias(config.alias)) ks.deleteEntry(config.alias)
        val secret = try {
            generateWrapKey(config.alias, unlockedDeviceRequired = true)
        } catch (e: Exception) {
            // Android 12–14 trên máy chưa từng đặt khóa màn hình: Keystore không tạo được khóa
            // setUnlockedDeviceRequired ("User ECDH key missing"). Không có khóa màn hình thì ràng buộc này không có
            // tác dụng, nên tạo khóa không ràng buộc. Máy có khóa màn hình vẫn báo lỗi như cũ.
            if (!DbKeyRules.retryWithoutUnlockedDeviceRequired(e, deviceSecure())) throw e
            if (ks.containsAlias(config.alias)) ks.deleteEntry(config.alias)
            generateWrapKey(config.alias, unlockedDeviceRequired = false)
        }
        val cipher = Cipher.getInstance(TRANSFORMATION)
        cipher.init(Cipher.ENCRYPT_MODE, secret)
        val out = DbKeyRules.pack(cipher.iv, cipher.doFinal(key))
        val tmp = File(context.noBackupFilesDir, "${config.fileName}.tmp")
        FileOutputStream(tmp).use {
            it.write(out)
            it.fd.sync()
        }
        if (!tmp.renameTo(wrappedFile(config))) {
            tmp.delete()
            throw IllegalStateException("rename")
        }
    }

    private fun generateWrapKey(alias: String, unlockedDeviceRequired: Boolean): SecretKey {
        val gen = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, KEYSTORE)
        gen.init(
            KeyGenParameterSpec.Builder(alias, KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT)
                .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
                .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
                .setKeySize(256)
                .setUnlockedDeviceRequired(unlockedDeviceRequired)
                .build(),
        )
        return gen.generateKey()
    }

    /** Máy có khóa màn hình an toàn (mã PIN, hình vẽ, mật khẩu). */
    private fun deviceSecure(): Boolean = context.getSystemService(KeyguardManager::class.java)?.isDeviceSecure ?: true

    private fun deleteBlocking(config: PbKeyStoreConfig) {
        // Xóa bản khóa trước: dữ liệu không đọc được ngay cả khi xóa alias lỗi.
        val f = wrappedFile(config)
        if (f.exists() && !f.delete()) throw IllegalStateException("delete")
        val ks = keyStore()
        if (ks.containsAlias(config.alias)) ks.deleteEntry(config.alias)
    }
}
