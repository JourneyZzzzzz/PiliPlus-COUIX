package com.example.piliplus

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.graphics.Point
import android.hardware.display.DisplayManager
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.DisplayMetrics
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import kotlin.math.hypot

class MainActivity : AudioServiceActivity() {

    companion object {
        private const val DISPLAY_METRICS_CHANNEL = "com.example.piliplus/display_metrics"
        private const val FOLDABLE_METHOD_CHANNEL = "com.example.piliplus/foldable"
        private const val FOLDABLE_EVENT_CHANNEL = "com.example.piliplus/foldable_events"
        private const val POST_FOLD_SETTLE_DELAY_MS = 200L
    }

    private val foldHelper = Xiaomi18FoldHelper()
    private val mainHandler = Handler(Looper.getMainLooper())

    private var displayManager: DisplayManager? = null
    private var eventSink: EventChannel.EventSink? = null

    private var foldAutoAdaptation: Boolean = true
    private var outerLockPortrait: Boolean = true
    private var dynamicRefreshRate: Boolean = false
    private var isVideoPageActive: Boolean = false
    private var isVideoPlaying: Boolean = false
    private var videoFps: Float = 0f
    private var isTabletopHover: Boolean = false

    private var lastDartRequestedOrientation: Int = ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED

    private val delayedResyncRunnable = Runnable {
        if (!isFinishing && !isDestroyed) {
            resyncFoldableState(forceRefreshRate = true)
        }
    }

    private val displayListener = object : DisplayManager.DisplayListener {
        override fun onDisplayAdded(displayId: Int) = Unit

        override fun onDisplayRemoved(displayId: Int) = Unit

        override fun onDisplayChanged(displayId: Int) {
            val activeDisplay = foldHelper.currentDisplay(this@MainActivity)
            if (activeDisplay != null && activeDisplay.displayId == displayId) {
                resyncFoldableState(forceRefreshRate = true)
                scheduleDelayedResync()
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            DISPLAY_METRICS_CHANNEL,
        ).setMethodCallHandler { call, result ->
            if (call.method == "getDisplayMetrics") {
                result.success(readDisplayMetrics())
            } else {
                result.notImplemented()
            }
        }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FOLDABLE_METHOD_CHANNEL,
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "getMetrics" -> {
                    result.success(foldHelper.buildMetricsMap(this))
                }
                "updatePolicy" -> {
                    call.argument<Boolean>("foldAutoAdaptation")?.let {
                        foldAutoAdaptation = it
                    }
                    call.argument<Boolean>("outerLockPortrait")?.let {
                        outerLockPortrait = it
                    }
                    call.argument<Boolean>("dynamicRefreshRate")?.let {
                        dynamicRefreshRate = it
                    }
                    applyFoldableOrientation()
                    foldHelper.syncDisplayRefreshRate(
                        activity = this,
                        dynamicRefreshRateEnabled = dynamicRefreshRate,
                        isVideoPlaying = isVideoPlaying,
                        videoFps = videoFps,
                        force = true,
                    )
                    result.success(null)
                }
                "updateVideoState" -> {
                    call.argument<Boolean>("isVideoPageActive")?.let {
                        isVideoPageActive = it
                    }
                    call.argument<Boolean>("isPlaying")?.let {
                        isVideoPlaying = it
                    }
                    call.argument<Double>("videoFps")?.let {
                        videoFps = it.toFloat()
                    }
                    call.argument<Boolean>("isTabletopHover")?.let {
                        isTabletopHover = it
                    }
                    applyFoldableOrientation()
                    val rate = foldHelper.syncDisplayRefreshRate(
                        activity = this,
                        dynamicRefreshRateEnabled = dynamicRefreshRate,
                        isVideoPlaying = isVideoPlaying,
                        videoFps = videoFps,
                        force = false,
                    )
                    result.success(rate)
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            FOLDABLE_EVENT_CHANNEL,
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                eventSink = events
                try {
                    events?.success(foldHelper.buildMetricsMap(this@MainActivity))
                } catch (_: Throwable) {
                }
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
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

    override fun onCreate(savedInstanceState: Bundle?) {
        Xiaomi18FoldHelper.setCurrentActivity(this)
        super.onCreate(savedInstanceState)
        Xiaomi18FoldHelper.applyCutoutMode(this)
        try {
            displayManager = getSystemService(DisplayManager::class.java)?.also {
                it.registerDisplayListener(displayListener, mainHandler)
            }
        } catch (_: Throwable) {
        }
    }

    override fun onResume() {
        Xiaomi18FoldHelper.setCurrentActivity(this)
        super.onResume()
        resyncFoldableState(forceRefreshRate = false)
    }

    override fun onWindowFocusChanged(hasFocus: Boolean) {
        super.onWindowFocusChanged(hasFocus)
        if (hasFocus) {
            Xiaomi18FoldHelper.setCurrentActivity(this)
            Xiaomi18FoldHelper.applyCutoutMode(this)
            resyncFoldableState(forceRefreshRate = false)
        }
    }

    override fun onConfigurationChanged(newConfig: Configuration) {
        Xiaomi18FoldHelper.setCurrentActivity(this)
        super.onConfigurationChanged(newConfig)
        resyncFoldableState(forceRefreshRate = true)
        scheduleDelayedResync()
    }

    override fun onDestroy() {
        mainHandler.removeCallbacks(delayedResyncRunnable)
        try {
            displayManager?.unregisterDisplayListener(displayListener)
        } catch (_: Throwable) {
        }
        displayManager = null
        eventSink = null
        if (Xiaomi18FoldHelper.getCurrentActivity() === this) {
            Xiaomi18FoldHelper.setCurrentActivity(null)
        }
        super.onDestroy()
    }

    override fun setRequestedOrientation(requestedOrientation: Int) {
        lastDartRequestedOrientation = requestedOrientation
        super.setRequestedOrientation(resolveEffectiveOrientation(requestedOrientation))
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        AndroidHelper.ToDart.onUserLeaveHint?.run()
    }

    override fun onPictureInPictureModeChanged(
        isInPictureInPictureMode: Boolean,
        newConfig: Configuration?,
    ) {
        super.onPictureInPictureModeChanged(isInPictureInPictureMode, newConfig)
        AndroidHelper.isPipMode = isInPictureInPictureMode
        if (!isInPictureInPictureMode) {
            resyncFoldableState(forceRefreshRate = false)
        }
    }

    private fun scheduleDelayedResync() {
        mainHandler.removeCallbacks(delayedResyncRunnable)
        mainHandler.postDelayed(delayedResyncRunnable, POST_FOLD_SETTLE_DELAY_MS)
    }

    private fun resyncFoldableState(forceRefreshRate: Boolean) {
        Xiaomi18FoldHelper.applyCutoutMode(this)
        applyFoldableOrientation()
        foldHelper.syncDisplayRefreshRate(
            activity = this,
            dynamicRefreshRateEnabled = dynamicRefreshRate,
            isVideoPlaying = isVideoPlaying,
            videoFps = videoFps,
            force = forceRefreshRate,
        )
        try {
            window?.decorView?.requestApplyInsets()
        } catch (_: Throwable) {
        }
        if (AndroidHelper.isFoldable) {
            AndroidHelper.ToDart.onConfigurationChanged?.run()
        }
        try {
            eventSink?.success(foldHelper.buildMetricsMap(this))
        } catch (_: Throwable) {
        }
    }

    private fun applyFoldableOrientation() {
        if (!foldAutoAdaptation || !AndroidHelper.isFoldable || AndroidHelper.isPipMode) {
            return
        }
        val desired = resolveEffectiveOrientation(lastDartRequestedOrientation)
        if (requestedOrientation != desired) {
            super.setRequestedOrientation(desired)
        }
    }

    private fun resolveEffectiveOrientation(requested: Int): Int {
        if (!foldAutoAdaptation || !AndroidHelper.isFoldable || AndroidHelper.isPipMode) {
            return requested
        }
        val isInner = foldHelper.isInnerDisplay(this)
        val isPortraitLock = requested == ActivityInfo.SCREEN_ORIENTATION_PORTRAIT ||
            requested == ActivityInfo.SCREEN_ORIENTATION_SENSOR_PORTRAIT ||
            requested == ActivityInfo.SCREEN_ORIENTATION_USER_PORTRAIT
        val isLandscapeLock = requested == ActivityInfo.SCREEN_ORIENTATION_LANDSCAPE ||
            requested == ActivityInfo.SCREEN_ORIENTATION_REVERSE_LANDSCAPE ||
            requested == ActivityInfo.SCREEN_ORIENTATION_SENSOR_LANDSCAPE ||
            requested == ActivityInfo.SCREEN_ORIENTATION_USER_LANDSCAPE

        if (isInner) {
            if (isTabletopHover) {
                return ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            }
            if (isPortraitLock) {
                return ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            }
            return requested
        }

        if (isLandscapeLock || isVideoPageActive) {
            return requested
        }
        return if (outerLockPortrait) {
            ActivityInfo.SCREEN_ORIENTATION_PORTRAIT
        } else {
            requested
        }
    }
}
