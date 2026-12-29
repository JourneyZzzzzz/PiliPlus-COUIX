package com.example.piliplus

import android.content.res.Configuration
import android.graphics.Point
import android.os.Build
import android.os.Bundle
import android.util.DisplayMetrics
import android.view.WindowManager.LayoutParams
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.hypot

class MainActivity : AudioServiceActivity() {
    companion object {
        private const val DISPLAY_METRICS_CHANNEL = "com.example.piliplus/display_metrics"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DISPLAY_METRICS_CHANNEL
        ).setMethodCallHandler { call, result ->
            if (call.method == "getDisplayMetrics") {
                result.success(readDisplayMetrics())
            } else {
                result.notImplemented()
            }
        }
    }

    private fun readDisplayMetrics(): Map<String, Any> {
        val dm: DisplayMetrics = resources.displayMetrics
        val widthPx: Int
        val heightPx: Int
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = windowManager.maximumWindowMetrics.bounds
            widthPx = bounds.width()
            heightPx = bounds.height()
        } else {
            val realSize = Point()
            @Suppress("DEPRECATION")
            windowManager.defaultDisplay.getRealSize(realSize)
            widthPx = realSize.x
            heightPx = realSize.y
        }
        val xdpi = if (dm.xdpi > 60f && dm.xdpi < 1200f) dm.xdpi else dm.densityDpi.toFloat()
        val ydpi = if (dm.ydpi > 60f && dm.ydpi < 1200f) dm.ydpi else dm.densityDpi.toFloat()
        val widthInches = if (xdpi > 0f) widthPx / xdpi.toDouble() else 0.0
        val heightInches = if (ydpi > 0f) heightPx / ydpi.toDouble() else 0.0
        val diagonalInches = hypot(widthInches, heightInches)
        return mapOf(
            "hasHingeSensor" to AndroidHelper.isFoldable,
            "diagonalInches" to diagonalInches,
            "widthInches" to widthInches,
            "heightInches" to heightInches,
        )
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (AndroidHelper.isFoldable) {
            AndroidHelper.ToDart.onConfigurationChanged?.run()
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            window.attributes.layoutInDisplayCutoutMode =
                LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
        }
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        AndroidHelper.ToDart.onUserLeaveHint?.run()
    }

    override fun onPictureInPictureModeChanged(isInPictureInPictureMode: Boolean, newConfig: Configuration?) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        AndroidHelper.isPipMode = isInPictureInPictureMode
    }
}
