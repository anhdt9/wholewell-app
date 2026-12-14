package dev.platformbridge.platform_bridge

import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class DbKeyRulesTest {
    @Test
    fun taoLaiKhongRangBuocChiKhiMayKhongCoKhoaManHinh() {
        val keystoreError = java.security.ProviderException("Keystore key generation failed")
        assertTrue(DbKeyRules.retryWithoutUnlockedDeviceRequired(keystoreError, deviceSecure = false))
        // Máy có khóa màn hình: giữ lỗi, không bỏ ràng buộc.
        assertFalse(DbKeyRules.retryWithoutUnlockedDeviceRequired(keystoreError, deviceSecure = true))
        // Lỗi khác (vd. ghi tệp): không tạo lại.
        assertFalse(DbKeyRules.retryWithoutUnlockedDeviceRequired(IllegalStateException("rename"), deviceSecure = false))
    }

    @Test
    fun phanLoaiBonTrangThai() {
        assertEquals("absent", DbKeyRules.classify(false, false, null))
        assertEquals("absent", DbKeyRules.classify(false, true, null))
        assertEquals("lost", DbKeyRules.classify(true, false, null))
        assertEquals("lost", DbKeyRules.classify(true, true, DbKeyRules.Failure.PERMANENTLY_INVALIDATED))
        assertEquals("unavailable", DbKeyRules.classify(true, true, DbKeyRules.Failure.OTHER))
        assertEquals("present", DbKeyRules.classify(true, true, null))
    }

    @Test
    fun tepHongChiLaMatKhoaKhiMayDangMoKhoa() {
        assertEquals("lost", DbKeyRules.classify(true, true, DbKeyRules.Failure.CORRUPTED, deviceUnlocked = true))
        assertEquals("unavailable", DbKeyRules.classify(true, true, DbKeyRules.Failure.CORRUPTED, deviceUnlocked = false))
        // Lỗi khác vẫn là chưa đọc được dù máy đang mở khóa.
        assertEquals("unavailable", DbKeyRules.classify(true, true, DbKeyRules.Failure.OTHER, deviceUnlocked = true))
    }

    @Test
    fun dongGoiVaMoGoiBanKhoa() {
        val iv = ByteArray(12) { it.toByte() }
        val ct = ByteArray(48) { (100 + it).toByte() }
        val (iv2, ct2) = DbKeyRules.unpack(DbKeyRules.pack(iv, ct))!!
        assertArrayEquals(iv, iv2)
        assertArrayEquals(ct, ct2)
    }

    @Test
    fun tepHongCauTrucTraNull() {
        assertNull(DbKeyRules.unpack(ByteArray(0)))
        assertNull(DbKeyRules.unpack(byteArrayOf(0, 1, 2)))
        assertNull(DbKeyRules.unpack(byteArrayOf(12, 1, 2, 3)))
        // Độ dài IV đọc như số không dấu (byte 0xF0 = 240), không ném lỗi chỉ số.
        assertNull(DbKeyRules.unpack(byteArrayOf(0xF0.toByte(), 1)))
    }
}
