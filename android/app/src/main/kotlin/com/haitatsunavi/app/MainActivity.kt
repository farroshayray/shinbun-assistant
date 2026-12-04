package com.haitatsunavi.app

import android.app.PictureInPictureParams
import android.content.pm.PackageManager
import android.content.res.Configuration
import android.os.Build
import android.util.Rational
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Picture-in-Picture (jendela mengambang) saat mode Antar.
 *
 * Flutter memanggil "setAuto" true saat masuk mode Antar dan false saat keluar.
 * Selama aktif, menekan Home / gestur keluar memindahkan aplikasi ke jendela
 * kecil seperti navigasi Google Maps:
 *  - Android 12+  : setAutoEnterEnabled (animasi mulus dari sistem)
 *  - Android 8–11 : enterPictureInPictureMode di onUserLeaveHint
 * Perubahan status dikirim balik ke Flutter lewat "changed".
 */
class MainActivity : FlutterActivity() {
    private var autoPip = false
    private var channel: MethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "haitatsu/pip").apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "setAuto" -> {
                        autoPip = call.arguments as? Boolean ?: false
                        applyParams()
                        result.success(pipSupported())
                    }
                    "enterNow" -> {
                        result.success(enterPip())
                    }
                    "isSupported" -> result.success(pipSupported())
                    else -> result.notImplemented()
                }
            }
        }
    }

    private fun pipSupported(): Boolean =
        Build.VERSION.SDK_INT >= Build.VERSION_CODES.O &&
            packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE)

    private fun params(): PictureInPictureParams? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        val b = PictureInPictureParams.Builder().setAspectRatio(Rational(4, 5))
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            b.setAutoEnterEnabled(autoPip)
        }
        return b.build()
    }

    private fun applyParams() {
        if (!pipSupported()) return
        try {
            params()?.let { setPictureInPictureParams(it) }
        } catch (_: Exception) {
        }
    }

    private fun enterPip(): Boolean {
        if (!pipSupported()) return false
        return try {
            params()?.let { enterPictureInPictureMode(it) } ?: false
        } catch (_: Exception) {
            false
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        // Android 12+ masuk otomatis lewat setAutoEnterEnabled.
        if (autoPip && Build.VERSION.SDK_INT < Build.VERSION_CODES.S) enterPip()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        channel?.invokeMethod("changed", isInPictureInPictureMode)
    }
}
