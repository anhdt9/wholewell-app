package dev.platformbridge.platform_bridge

/**
 * Quy tắc thuần của kho khóa CSDL, không phụ thuộc Android, để test trên JVM
 * (packages/platform_bridge/android/src/test).
 */
object DbKeyRules {
    /** Lỗi khi giải mã bản khóa. */
    enum class Failure {
        PERMANENTLY_INVALIDATED,

        /** Tệp bản khóa hỏng: sai cấu trúc, sai tag GCM, hoặc khóa giải ra sai độ dài. */
        CORRUPTED,
        OTHER,
    }

    /**
     * Tạo khóa bọc có setUnlockedDeviceRequired lỗi: tạo lại không ràng buộc chỉ khi máy không có khóa màn hình an
     * toàn và lỗi là lỗi của Keystore (ProviderException). Android 12–14 chưa từng đặt khóa màn hình không tạo được
     * loại khóa này ("User ECDH key missing"); không có khóa màn hình thì ràng buộc không có tác dụng.
     */
    fun retryWithoutUnlockedDeviceRequired(error: Throwable, deviceSecure: Boolean): Boolean =
        !deviceSecure && error is java.security.ProviderException

    /** Độ dài khóa CSDL (byte). */
    const val KEY_LENGTH = 32

    /**
     * Phân loại kết quả đọc (docs/specs/encrypted-db.md, mục Khóa):
     * không có bản khóa → absent; có bản khóa mà alias không còn,
     * KeyPermanentlyInvalidatedException, hoặc tệp hỏng khi máy đang mở khóa → lost;
     * tệp hỏng khi máy đang khóa và mọi lỗi khác → unavailable.
     */
    fun classify(
        wrappedExists: Boolean,
        aliasExists: Boolean,
        failure: Failure?,
        deviceUnlocked: Boolean = true,
    ): String = when {
        !wrappedExists -> "absent"
        !aliasExists -> "lost"
        failure == Failure.PERMANENTLY_INVALIDATED -> "lost"
        failure == Failure.CORRUPTED -> if (deviceUnlocked) "lost" else "unavailable"
        failure != null -> "unavailable"
        else -> "present"
    }

    /** Bố cục tệp bản khóa: [độ dài IV, 1 byte][IV][bản mã kèm tag]. */
    fun pack(iv: ByteArray, ciphertext: ByteArray): ByteArray {
        require(iv.size in 1..255) { "iv" }
        return byteArrayOf(iv.size.toByte()) + iv + ciphertext
    }

    /** IV và bản mã; null khi tệp hỏng cấu trúc. */
    fun unpack(bytes: ByteArray): Pair<ByteArray, ByteArray>? {
        if (bytes.isEmpty()) return null
        val ivLen = bytes[0].toInt() and 0xFF
        if (ivLen == 0 || bytes.size <= 1 + ivLen) return null
        return bytes.copyOfRange(1, 1 + ivLen) to bytes.copyOfRange(1 + ivLen, bytes.size)
    }
}
