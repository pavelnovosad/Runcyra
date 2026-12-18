package com.athletics.athletics_app

import android.content.ContentValues
import android.content.Context
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import android.system.Os
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class MainActivity : FlutterFragmentActivity() {
    private val galleryChannel = "runcyra/gallery"
    private val unityRuntimeChannel = "runcyra/unity_runtime"
    private val unityBridgeSecurityChannel = "com.runcyra.unity_bridge_security"
    private val nativeSurfacesChannel = "runcyra/native_surfaces"
    private val bleHrChannelName = "runcyra/ble_hr"
    private val ocrChannelName = "runcyra/ocr"

    private var bleHeartRateManager: BleHeartRateManager? = null
    private var ocrHandler: OnDeviceOcrHandler? = null

    override fun onCreate(savedInstanceState: android.os.Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            galleryChannel,
        ).setMethodCallHandler { call, result ->
            if (call.method != "saveImageToGallery") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            val bytes = call.argument<ByteArray>("bytes")
            val fileName = call.argument<String>("fileName") ?: "overlay.png"
            val albumName = call.argument<String>("albumName") ?: "RUNCYRA"

            if (bytes == null) {
                result.error("missing_bytes", "Image bytes are missing.", null)
                return@setMethodCallHandler
            }

            try {
                val resolver = applicationContext.contentResolver
                val values = ContentValues().apply {
                    put(MediaStore.Images.Media.DISPLAY_NAME, fileName)
                    put(MediaStore.Images.Media.MIME_TYPE, "image/png")
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                        put(
                            MediaStore.Images.Media.RELATIVE_PATH,
                            "${Environment.DIRECTORY_PICTURES}/$albumName",
                        )
                        put(MediaStore.Images.Media.IS_PENDING, 1)
                    }
                }

                val uri = resolver.insert(
                    MediaStore.Images.Media.EXTERNAL_CONTENT_URI,
                    values,
                )

                if (uri == null) {
                    result.error("save_failed", "Could not create gallery entry.", null)
                    return@setMethodCallHandler
                }

                resolver.openOutputStream(uri)?.use { stream ->
                    stream.write(bytes)
                    stream.flush()
                } ?: run {
                    result.error("save_failed", "Could not open gallery output stream.", null)
                    return@setMethodCallHandler
                }

                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                    val completedValues = ContentValues().apply {
                        put(MediaStore.Images.Media.IS_PENDING, 0)
                    }
                    resolver.update(uri, completedValues, null, null)
                }

                result.success("Overlay uložen do fotek.")
            } catch (error: Exception) {
                result.error("save_failed", error.message, null)
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            unityRuntimeChannel,
        ).setMethodCallHandler { call, result ->
            if (call.method != "isUnityRuntimeAvailable") {
                result.notImplemented()
                return@setMethodCallHandler
            }

            result.success(isUnityRuntimeAvailable())
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            unityBridgeSecurityChannel,
        ).setMethodCallHandler { call, result ->
            if (call.method != "setBridgeHmacKey") {
                result.notImplemented()
                return@setMethodCallHandler
            }
            val key = call.argument<String>("key")?.trim().orEmpty()
            if (key.isEmpty()) {
                result.error("invalid_key", "Bridge HMAC key must be a non-empty string.", null)
                return@setMethodCallHandler
            }
            Os.setenv("RUNCYRA_UNITY_HMAC_KEY", key, false)
            result.success(true)
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            nativeSurfacesChannel,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "readSurfaceStatus" -> {
                    result.success(
                        RunCyraReadinessWidgetProvider.readStatus(applicationContext),
                    )
                }
                "exportSurfacePayload" -> {
                    val rawArgs = call.arguments as? Map<*, *>
                    if (rawArgs == null) {
                        result.error("invalid_args", "Surface payload must be a map.", null)
                        return@setMethodCallHandler
                    }
                    val payloadJson = JSONObject(rawArgs).toString()
                    val surfaceCount = (rawArgs["surfaceCount"] as? Number)?.toInt() ?: 0
                    result.success(
                        RunCyraReadinessWidgetProvider.savePayloadAndRefresh(
                            applicationContext,
                            payloadJson,
                            surfaceCount,
                        ),
                    )
                }
                "clearSurfacePayload" -> {
                    RunCyraReadinessWidgetProvider.clearPayload(applicationContext)
                    val playerPrefs = applicationContext.getSharedPreferences(
                        "${applicationContext.packageName}.v2.playerprefs",
                        Context.MODE_PRIVATE,
                    )
                    val editor = playerPrefs.edit()
                    listOf(
                        "unity_world_state_json",
                        "runcyra_trophy_room_state_v1",
                        "runcyra_field_tutorial_done",
                        "runcyra_tutorial_complete",
                        "runcyra_ghost_offset",
                    ).forEach { key -> editor.remove(key) }
                    editor.apply()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val bleChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            bleHrChannelName,
        )
        val bleManager = BleHeartRateManager(this, bleChannel)
        bleHeartRateManager = bleManager
        bleChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "scanAndConnect" -> bleManager.scanAndConnect(result)
                "disconnect" -> {
                    bleManager.disconnect()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        val ocr = OnDeviceOcrHandler(applicationContext)
        ocrHandler = ocr
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            ocrChannelName,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "recognizeText" -> ocr.recognizeText(call.argument<String>("path"), result)
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        bleHeartRateManager?.dispose()
        bleHeartRateManager = null
        ocrHandler?.dispose()
        ocrHandler = null
        super.onDestroy()
    }

    private fun isUnityRuntimeAvailable(): Boolean = false
}
