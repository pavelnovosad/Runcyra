package com.athletics.athletics_app

import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Test

class BleHeartRateManagerTest {
    @Test
    fun standardBleUuidConstantsMatchHeartRateProfile() {
        assertEquals(
            "0000180d-0000-1000-8000-00805f9b34fb",
            BleHeartRateManager.HR_SERVICE_UUID.toString(),
        )
        assertEquals(
            "00002a37-0000-1000-8000-00805f9b34fb",
            BleHeartRateManager.HR_MEASUREMENT_UUID.toString(),
        )
        assertEquals(
            "00002902-0000-1000-8000-00805f9b34fb",
            BleHeartRateManager.CCCD_UUID.toString(),
        )
    }

    @Test
    fun parses8BitHeartRateWithoutRrOrEnergyExpended() {
        val bytes = byteArrayOf(0x00.toByte(), 158.toByte())
        val parsed = BleHeartRateManager.parseHeartRateMeasurement(bytes)
        assertEquals(BleHeartRateManager.HeartRateMeasurement(bpm = 158, rrMs = null), parsed)
    }

    @Test
    fun parses16BitHeartRateWithEnergyExpendedAndRrInterval() {
        // flags: 0x01 (16-bit HR) | 0x08 (energy expended) | 0x10 (RR present) = 0x19
        // HR: 300 bpm -> 0x2C, 0x01
        // Energy Expended: 2 bytes skipped (0x10, 0x00)
        // RR: 512 ticks -> (512 * 1000 / 1024) = 500 ms -> 0x00, 0x02
        val bytes = byteArrayOf(
            0x19.toByte(),
            0x2C.toByte(),
            0x01.toByte(),
            0x10.toByte(),
            0x00.toByte(),
            0x00.toByte(),
            0x02.toByte(),
        )
        val parsed = BleHeartRateManager.parseHeartRateMeasurement(bytes)
        assertEquals(BleHeartRateManager.HeartRateMeasurement(bpm = 300, rrMs = 500), parsed)
    }

    @Test
    fun rejectsEmptyOrTruncatedMeasurements() {
        assertNull(BleHeartRateManager.parseHeartRateMeasurement(byteArrayOf()))
        assertNull(BleHeartRateManager.parseHeartRateMeasurement(byteArrayOf(0x00)))
        // 16-bit flag set but only 1 payload byte supplied
        assertNull(BleHeartRateManager.parseHeartRateMeasurement(byteArrayOf(0x01, 0x50)))
    }
}
