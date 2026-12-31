package com.bloom.bloom

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Canal nativo de BLOOM: permisos de audio, escaneo MediaStore, metadatos
 * técnicos y portadas. El trabajo pesado se ejecuta fuera del hilo principal.
 */
class MediaBridge(
    private val activity: Activity,
    messenger: BinaryMessenger,
) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, "com.bloom.bloom/media")
    private val mainHandler = Handler(Looper.getMainLooper())
    private val executor = Executors.newSingleThreadExecutor()
    private var pendingPermissionResult: MethodChannel.Result? = null

    init {
        channel.setMethodCallHandler(this)
    }

    private fun requiredPermission(): String =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }

    private fun isGranted(): Boolean =
        activity.checkSelfPermission(requiredPermission()) == PackageManager.PERMISSION_GRANTED

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "checkPermission" -> result.success(if (isGranted()) "granted" else "denied")
            "androidSdkInt" -> result.success(Build.VERSION.SDK_INT)
            "requestPermission" -> requestPermission(result)
            "openAppSettings" -> {
                openAppSettings()
                result.success(null)
            }
            "scanAudio" -> runAsync(result) { MediaStoreScanner.scan(activity) }
            "technicalMetadata" -> {
                val uri = call.argument<String>("uri") ?: ""
                runAsync(result) { TechnicalMetadataReader.read(activity, uri) }
            }
            "artwork" -> {
                val uri = call.argument<String>("uri") ?: ""
                val key = call.argument<String>("key") ?: "art"
                runAsync(result) { AlbumArtCache.load(activity, uri, key) }
            }
            else -> result.notImplemented()
        }
    }

    private fun <T> runAsync(result: MethodChannel.Result, work: () -> T) {
        executor.execute {
            try {
                val value = work()
                mainHandler.post { result.success(value) }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error("MEDIA_ERROR", error.message ?: "Error de acceso al audio", null)
                }
            }
        }
    }

    private fun requestPermission(result: MethodChannel.Result) {
        if (isGranted()) {
            result.success("granted")
            return
        }
        if (pendingPermissionResult != null) {
            result.success("denied")
            return
        }
        pendingPermissionResult = result
        activity.requestPermissions(arrayOf(requiredPermission()), REQUEST_CODE)
    }

    fun onRequestPermissionsResult(requestCode: Int, grantResults: IntArray) {
        if (requestCode != REQUEST_CODE) return
        val result = pendingPermissionResult ?: return
        pendingPermissionResult = null
        if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
            result.success("granted")
        } else {
            val canAskAgain = activity.shouldShowRequestPermissionRationale(requiredPermission())
            result.success(if (canAskAgain) "denied" else "permanentlyDenied")
        }
    }

    private fun openAppSettings() {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", activity.packageName, null),
        )
        intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        activity.startActivity(intent)
    }

    companion object {
        private const val REQUEST_CODE = 4107
    }
}
