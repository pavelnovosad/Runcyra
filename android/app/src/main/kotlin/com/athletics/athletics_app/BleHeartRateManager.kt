package com.athletics.athletics_app

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothGatt
import android.bluetooth.BluetoothGattCallback
import android.bluetooth.BluetoothGattCharacteristic
import android.bluetooth.BluetoothGattDescriptor
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothProfile
import android.bluetooth.le.BluetoothLeScanner
import android.bluetooth.le.ScanCallback
import android.bluetooth.le.ScanFilter
import android.bluetooth.le.ScanResult
import android.bluetooth.le.ScanSettings
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.ParcelUuid
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

/**
 * Manages BLE Heart Rate Profile (0x180D) scanning, GATT connection, and
 * heart-rate / RR-interval notifications over the `runcyra/ble_hr` channel.
 */
class BleHeartRateManager(
    private val activity: Activity,
    private val channel: MethodChannel,
) {
    internal data class HeartRateMeasurement(
        val bpm: Int,
        val rrMs: Int?,
    )

    companion object {
        private const val REQUEST_CODE_BLE = 4107
        private const val SCAN_TIMEOUT_MS = 8000L

        val HR_SERVICE_UUID: UUID = UUID.fromString("0000180d-0000-1000-8000-00805f9b34fb")
        val HR_MEASUREMENT_UUID: UUID = UUID.fromString("00002a37-0000-1000-8000-00805f9b34fb")
        val CCCD_UUID: UUID = UUID.fromString("00002902-0000-1000-8000-00805f9b34fb")

        internal fun parseHeartRateMeasurement(bytes: ByteArray): HeartRateMeasurement? {
            if (bytes.size < 2) return null
            val flags = bytes[0].toInt() and 0xFF
            val is16BitHr = (flags and 0x01) != 0
            val hasEnergyExpended = (flags and 0x08) != 0
            val hasRrInterval = (flags and 0x10) != 0

            var offset = 1
            val bpm = if (is16BitHr) {
                if (bytes.size < offset + 2) return null
                val v = (bytes[offset].toInt() and 0xFF) or ((bytes[offset + 1].toInt() and 0xFF) shl 8)
                offset += 2
                v
            } else {
                val v = bytes[offset].toInt() and 0xFF
                offset += 1
                v
            }

            if (hasEnergyExpended) {
                offset += 2
            }

            var rrMs: Int? = null
            if (hasRrInterval && bytes.size >= offset + 2) {
                val rrRaw = (bytes[offset].toInt() and 0xFF) or ((bytes[offset + 1].toInt() and 0xFF) shl 8)
                rrMs = ((rrRaw * 1000.0) / 1024.0).toInt()
            }

            return HeartRateMeasurement(bpm = bpm, rrMs = rrMs)
        }
    }

    private val context: Context = activity.applicationContext
    private val mainHandler = Handler(Looper.getMainLooper())

    private var scanner: BluetoothLeScanner? = null
    private var scanCallback: ScanCallback? = null
    private var bluetoothGatt: BluetoothGatt? = null
    private var pendingScanResult: MethodChannel.Result? = null
    private var timeoutRunnable: Runnable? = null

    fun scanAndConnect(result: MethodChannel.Result) {
        val manager = context.getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        val adapter = manager?.adapter
        if (adapter == null || !adapter.isEnabled) {
            result.success(mapOf("connected" to false, "reason" to "bluetooth_unavailable"))
            return
        }

        val requiredPermissions = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(Manifest.permission.BLUETOOTH_SCAN, Manifest.permission.BLUETOOTH_CONNECT)
        } else {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }

        val missingPermissions = requiredPermissions.filter {
            context.checkSelfPermission(it) != PackageManager.PERMISSION_GRANTED
        }
        if (missingPermissions.isNotEmpty()) {
            activity.requestPermissions(missingPermissions.toTypedArray(), REQUEST_CODE_BLE)
            result.success(mapOf("connected" to false, "reason" to "permission_requested"))
            return
        }

        val leScanner = adapter.bluetoothLeScanner
        if (leScanner == null) {
            result.success(mapOf("connected" to false, "reason" to "bluetooth_unavailable"))
            return
        }

        stopActiveScan()
        closeGatt()
        pendingScanResult?.let {
            it.success(mapOf("connected" to false, "reason" to "cancelled"))
        }
        pendingScanResult = result

        val callback = object : ScanCallback() {
            @SuppressLint("MissingPermission")
            override fun onScanResult(callbackType: Int, scanResult: ScanResult) {
                val device = scanResult.device ?: return
                stopActiveScan()
                cancelTimeout()
                bluetoothGatt = device.connectGatt(
                    context,
                    false,
                    gattCallback,
                    BluetoothDevice.TRANSPORT_LE,
                )
            }

            override fun onScanFailed(errorCode: Int) {
                stopActiveScan()
                cancelTimeout()
                finishPendingScan(connected = false, reason = "scan_failed_$errorCode")
            }
        }

        scanner = leScanner
        scanCallback = callback

        val filter = ScanFilter.Builder()
            .setServiceUuid(ParcelUuid(HR_SERVICE_UUID))
            .build()
        val settings = ScanSettings.Builder()
            .setScanMode(ScanSettings.SCAN_MODE_LOW_LATENCY)
            .build()

        val timeout = Runnable {
            stopActiveScan()
            finishPendingScan(connected = false, reason = "timeout")
        }
        timeoutRunnable = timeout
        mainHandler.postDelayed(timeout, SCAN_TIMEOUT_MS)

        try {
            @SuppressLint("MissingPermission")
            fun startScanInternal() {
                leScanner.startScan(listOf(filter), settings, callback)
            }
            startScanInternal()
        } catch (_: SecurityException) {
            stopActiveScan()
            cancelTimeout()
            finishPendingScan(connected = false, reason = "permission_denied")
        }
    }

    @SuppressLint("MissingPermission")
    fun disconnect() {
        stopActiveScan()
        cancelTimeout()
        finishPendingScan(connected = false, reason = "disconnected")
        closeGatt()
    }

    fun dispose() {
        disconnect()
        mainHandler.removeCallbacksAndMessages(null)
    }

    private fun finishPendingScan(
        connected: Boolean,
        deviceName: String? = null,
        reason: String? = null,
    ) {
        val res = pendingScanResult ?: return
        pendingScanResult = null
        val payload = mutableMapOf<String, Any?>("connected" to connected)
        if (!deviceName.isNullOrBlank()) {
            payload["deviceName"] = deviceName
        }
        if (!reason.isNullOrBlank()) {
            payload["reason"] = reason
        }
        mainHandler.post { res.success(payload) }
    }

    @SuppressLint("MissingPermission")
    private fun stopActiveScan() {
        val activeScanner = scanner
        val activeCallback = scanCallback
        scanner = null
        scanCallback = null
        if (activeScanner != null && activeCallback != null) {
            try {
                activeScanner.stopScan(activeCallback)
            } catch (_: SecurityException) {
            } catch (_: IllegalStateException) {
            }
        }
    }

    private fun cancelTimeout() {
        timeoutRunnable?.let { mainHandler.removeCallbacks(it) }
        timeoutRunnable = null
    }

    @SuppressLint("MissingPermission")
    private fun closeGatt() {
        val gatt = bluetoothGatt
        bluetoothGatt = null
        if (gatt != null) {
            try {
                gatt.disconnect()
                gatt.close()
            } catch (_: SecurityException) {
            }
        }
    }

    private val gattCallback = object : BluetoothGattCallback() {
        @SuppressLint("MissingPermission")
        override fun onConnectionStateChange(gatt: BluetoothGatt, status: Int, newState: Int) {
            if (gatt != bluetoothGatt) return
            if (newState == BluetoothProfile.STATE_CONNECTED && status == BluetoothGatt.GATT_SUCCESS) {
                val deviceName = try {
                    gatt.device?.name
                } catch (_: SecurityException) {
                    null
                } ?: "BLE HR Senzor"
                finishPendingScan(connected = true, deviceName = deviceName)
                try {
                    gatt.discoverServices()
                } catch (_: SecurityException) {
                }
            } else if (newState == BluetoothProfile.STATE_DISCONNECTED) {
                finishPendingScan(connected = false, reason = "gatt_disconnected")
                closeGatt()
            }
        }

        @SuppressLint("MissingPermission")
        override fun onServicesDiscovered(gatt: BluetoothGatt, status: Int) {
            if (gatt != bluetoothGatt) return
            if (status != BluetoothGatt.GATT_SUCCESS) return
            val service = gatt.getService(HR_SERVICE_UUID) ?: return
            val hrChar = service.getCharacteristic(HR_MEASUREMENT_UUID) ?: return
            try {
                gatt.setCharacteristicNotification(hrChar, true)
                val descriptor = hrChar.getDescriptor(CCCD_UUID) ?: return
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                    gatt.writeDescriptor(descriptor, BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE)
                } else {
                    @Suppress("DEPRECATION")
                    descriptor.value = BluetoothGattDescriptor.ENABLE_NOTIFICATION_VALUE
                    @Suppress("DEPRECATION")
                    gatt.writeDescriptor(descriptor)
                }
            } catch (_: SecurityException) {
            }
        }

        @Suppress("DEPRECATION", "OVERRIDE_DEPRECATION")
        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
        ) {
            if (gatt != bluetoothGatt) return
            if (characteristic.uuid != HR_MEASUREMENT_UUID) return
            val bytes = characteristic.value ?: return
            emitHeartRateSample(gatt, bytes)
        }

        override fun onCharacteristicChanged(
            gatt: BluetoothGatt,
            characteristic: BluetoothGattCharacteristic,
            value: ByteArray,
        ) {
            if (gatt != bluetoothGatt) return
            if (characteristic.uuid != HR_MEASUREMENT_UUID) return
            emitHeartRateSample(gatt, value)
        }
    }

    @SuppressLint("MissingPermission")
    private fun emitHeartRateSample(gatt: BluetoothGatt, bytes: ByteArray) {
        if (gatt != bluetoothGatt) return
        val measurement = parseHeartRateMeasurement(bytes) ?: return

        val deviceName = try {
            gatt.device?.name
        } catch (_: SecurityException) {
            null
        } ?: "BLE HR Senzor"

        val payload = mutableMapOf<String, Any?>(
            "bpm" to measurement.bpm,
            "deviceName" to deviceName,
        )
        if (measurement.rrMs != null) {
            payload["rrMs"] = measurement.rrMs
        }

        mainHandler.post {
            channel.invokeMethod("onHeartRateSample", payload)
        }
    }
}
