package com.example.piliplus

import android.content.pm.ActivityInfo
import android.content.res.Configuration
import android.hardware.display.DisplayManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : AudioServiceActivity() {

    companion object {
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
                events?.success(foldHelper.buildMetricsMap(this@MainActivity))
            }

            override fun onCancel(arguments: Any?) {
                eventSink = null
            }
        })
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
            // Unfolded inner screen (2364x1672): never trap the app in portrait lock,
            // matching BILIDUO MainActivity.H(). Explicit landscape fullscreen is preserved.
            if (isTabletopHover) {
                return ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            }
            if (isPortraitLock) {
                return ActivityInfo.SCREEN_ORIENTATION_UNSPECIFIED
            }
            return requested
        }

        // Folded outer cover screen (1168x1712): keep browsing steadily in portrait
        // unless watching a video or explicitly in landscape fullscreen.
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
