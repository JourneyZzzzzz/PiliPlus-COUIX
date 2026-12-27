package com.example.piliplus

import android.app.Activity
import android.graphics.Point
import android.graphics.Rect
import android.os.Build
import android.view.Display
import android.view.WindowManager
import android.view.WindowManager.LayoutParams
import java.lang.ref.WeakReference
import kotlin.math.abs
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Xiaomi 18 Fold (`lhasa`) and generic Android foldable display helper.
 *
 * Ports the physical display classification, cutout policy, and LTPO/ARR
 * refresh-rate matching logic from BILIDUO while keeping PiliPlus's own UI intact.
 */
class Xiaomi18FoldHelper {

    companion object {
        const val LHASA_DEVICE = "lhasa"
        const val LHASA_INNER_LONG_PX = 2364
        const val LHASA_INNER_SHORT_PX = 1672
        const val LHASA_OUTER_LONG_PX = 1712
        const val LHASA_OUTER_SHORT_PX = 1168

        @Volatile
        private var currentActivityRef: WeakReference<Activity> = WeakReference(null)

        @JvmStatic
        fun setCurrentActivity(activity: Activity?) {
            currentActivityRef = WeakReference(activity)
        }

        @JvmStatic
        fun getCurrentActivity(): Activity? = currentActivityRef.get()

        @JvmStatic
        fun isLhasa(): Boolean = Build.DEVICE.equals(LHASA_DEVICE, ignoreCase = true)

        fun applyCutoutMode(activity: Activity) {
            try {
                val window = activity.window ?: return
                val attrs = window.attributes
                val desired = when {
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.R ->
                        LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_ALWAYS
                    Build.VERSION.SDK_INT >= Build.VERSION_CODES.P ->
                        LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                    else -> return
                }
                if (attrs.layoutInDisplayCutoutMode != desired) {
                    attrs.layoutInDisplayCutoutMode = desired
                    window.attributes = attrs
                }
            } catch (_: Throwable) {
            }
        }
    }

    private var lastDisplayId: Int = -1
    private var lastPhysicalWidth: Int = -1
    private var lastPhysicalHeight: Int = -1
    private var lastModeId: Int = -1
    private var lastRefreshRate: Float = -1f
    private var lastPowerBalanced: Boolean? = null

    @Suppress("DEPRECATION")
    fun currentDisplay(activity: Activity): Display? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                activity.display
            } else {
                activity.windowManager?.defaultDisplay
            }
        } catch (_: Throwable) {
            null
        }
    }

    @Suppress("DEPRECATION")
    fun currentWindowBounds(activity: Activity): Rect {
        val wm = activity.getSystemService(WindowManager::class.java)
        if (wm != null) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                return wm.currentWindowMetrics.bounds
            }
            val size = Point()
            wm.defaultDisplay?.getRealSize(size)
            if (size.x > 0 && size.y > 0) {
                return Rect(0, 0, size.x, size.y)
            }
        }
        val dm = activity.resources.displayMetrics
        return Rect(0, 0, max(1, dm.widthPixels), max(1, dm.heightPixels))
    }

    fun isInnerByDimensions(density: Float, widthPx: Int, heightPx: Int): Boolean {
        val minPx = min(widthPx, heightPx)
        val maxPx = max(widthPx, heightPx)
        if (isLhasa()) {
            val distInner = abs(maxPx - LHASA_INNER_LONG_PX) + abs(minPx - LHASA_INNER_SHORT_PX)
            val distOuter = abs(maxPx - LHASA_OUTER_LONG_PX) + abs(minPx - LHASA_OUTER_SHORT_PX)
            return distInner <= distOuter
        }
        return density > 0f && (minPx / density) >= 512f
    }

    fun isInnerDisplay(activity: Activity): Boolean {
        val density = activity.resources.displayMetrics.density
        val mode = try {
            currentDisplay(activity)?.mode
        } catch (_: Throwable) {
            null
        }
        if (mode != null && mode.physicalWidth > 0 && mode.physicalHeight > 0) {
            return isInnerByDimensions(density, mode.physicalWidth, mode.physicalHeight)
        }
        val wm = activity.getSystemService(WindowManager::class.java)
        if (wm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val maxBounds = wm.maximumWindowMetrics.bounds
            if (maxBounds.width() > 0 && maxBounds.height() > 0) {
                return isInnerByDimensions(density, maxBounds.width(), maxBounds.height())
            }
            val curBounds = wm.currentWindowMetrics.bounds
            if (curBounds.width() > 0 && curBounds.height() > 0) {
                return isInnerByDimensions(density, curBounds.width(), curBounds.height())
            }
        }
        val dm = activity.resources.displayMetrics
        return isInnerByDimensions(density, dm.widthPixels, dm.heightPixels)
    }

    fun resolveSlot(activity: Activity): String {
        val bounds = currentWindowBounds(activity)
        val widthPx = max(1, bounds.width())
        val heightPx = max(1, bounds.height())
        val isInner = isInnerDisplay(activity)
        return when {
            isInner && widthPx >= heightPx -> "innerLandscape"
            isInner -> "innerPortrait"
            widthPx >= heightPx -> "outerLandscape"
            else -> "outerPortrait"
        }
    }

    fun buildMetricsMap(activity: Activity): Map<String, Any> {
        val bounds = currentWindowBounds(activity)
        val widthPx = max(1, bounds.width())
        val heightPx = max(1, bounds.height())
        val density = activity.resources.displayMetrics.density.toDouble()
        val display = currentDisplay(activity)
        val mode = try {
            display?.mode
        } catch (_: Throwable) {
            null
        }
        val rotation = try {
            display?.rotation ?: 0
        } catch (_: Throwable) {
            0
        }
        val isInner = isInnerDisplay(activity)
        val slot = when {
            isInner && widthPx >= heightPx -> "innerLandscape"
            isInner -> "innerPortrait"
            widthPx >= heightPx -> "outerLandscape"
            else -> "outerPortrait"
        }
        return mapOf(
            "isLhasa" to isLhasa(),
            "isFoldable" to AndroidHelper.isFoldable,
            "isInnerScreen" to isInner,
            "widthPx" to widthPx,
            "heightPx" to heightPx,
            "physicalWidthPx" to (mode?.physicalWidth ?: widthPx),
            "physicalHeightPx" to (mode?.physicalHeight ?: heightPx),
            "density" to density,
            "rotation" to rotation,
            "slot" to slot,
            "refreshRate" to ((mode?.refreshRate ?: 60f).roundToInt()),
        )
    }

    /**
     * Re-matches Display.Mode for the current physical resolution on fold/unfold,
     * and optionally adapts refresh rate for video playback (LTPO / ARR) like BILIDUO.
     */
    fun syncDisplayRefreshRate(
        activity: Activity,
        dynamicRefreshRateEnabled: Boolean,
        isVideoPlaying: Boolean,
        videoFps: Float,
        force: Boolean,
    ): Int {
        val display = currentDisplay(activity) ?: return 120
        val currentMode = try {
            display.mode
        } catch (_: Throwable) {
            null
        } ?: return 120

        val physW = currentMode.physicalWidth
        val physH = currentMode.physicalHeight
        val sameResModes = display.supportedModes.filter {
            it.physicalWidth == physW && it.physicalHeight == physH && it.refreshRate > 0f
        }
        if (sameResModes.isEmpty()) {
            return currentMode.refreshRate.roundToInt()
        }

        val physicalChanged =
            display.displayId != lastDisplayId ||
                physW != lastPhysicalWidth ||
                physH != lastPhysicalHeight

        if (!dynamicRefreshRateEnabled && !physicalChanged && !force) {
            return currentMode.refreshRate.roundToInt()
        }

        val desiredModeId: Int
        val desiredRate: Float
        val powerBalanced: Boolean
        val boostOnTouch: Boolean

        if (!dynamicRefreshRateEnabled) {
            // Release explicit mode lock on fold/unfold so HyperOS LTPO manages rate natively.
            desiredModeId = 0
            desiredRate = 0f
            powerBalanced = true
            boostOnTouch = true
        } else {
            val targetFps: Float = if (isVideoPlaying && videoFps > 0f && videoFps <= 62f) {
                when {
                    videoFps in 18.0f..25.5f -> 24f
                    videoFps in 25.5f..32.0f -> 30f
                    else -> 60f
                }
            } else {
                sameResModes.maxOf { it.refreshRate }
            }

            val bestMode = sameResModes.minWithOrNull(
                compareBy<Display.Mode>(
                    { mode -> if (mode.refreshRate + 0.5f >= targetFps) 0 else 1 },
                    { mode -> abs(mode.refreshRate - targetFps) },
                    { mode -> mode.modeId },
                ),
            )
            desiredModeId = bestMode?.modeId ?: 0
            desiredRate = bestMode?.refreshRate ?: targetFps
            powerBalanced = isVideoPlaying
            boostOnTouch = !isVideoPlaying
        }

        if (force ||
            physicalChanged ||
            desiredModeId != lastModeId ||
            abs(desiredRate - lastRefreshRate) >= 0.5f ||
            lastPowerBalanced != powerBalanced
        ) {
            lastDisplayId = display.displayId
            lastPhysicalWidth = physW
            lastPhysicalHeight = physH
            lastModeId = desiredModeId
            lastRefreshRate = desiredRate
            lastPowerBalanced = powerBalanced
            try {
                val window = activity.window ?: return currentMode.refreshRate.roundToInt()
                val attrs = window.attributes
                attrs.preferredDisplayModeId = desiredModeId
                attrs.preferredRefreshRate = desiredRate
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                    attrs.setFrameRatePowerSavingsBalanced(powerBalanced)
                    attrs.setFrameRateBoostOnTouchEnabled(boostOnTouch)
                }
                window.attributes = attrs
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.VANILLA_ICE_CREAM) {
                    window.peekDecorView()?.setRequestedFrameRate(
                        if (desiredRate > 0f) desiredRate else Float.NaN,
                    )
                }
            } catch (_: Throwable) {
            }
        }
        return if (desiredRate > 0f) desiredRate.roundToInt() else currentMode.refreshRate.roundToInt()
    }
}
