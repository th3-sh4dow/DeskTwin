package com.bicky.bickysync

import android.accessibilityservice.AccessibilityService
import android.accessibilityservice.GestureDescription
import android.graphics.Path
import android.util.DisplayMetrics
import android.view.accessibility.AccessibilityEvent

/**
 * Official Android AccessibilityService allowing the user's paired PC to send
 * taps, swipes, and Back/Home/Recents actions during an active Remote session.
 * Disabled by default until the user explicitly enables it in Settings.
 */
class BickySyncRemoteService : AccessibilityService() {

    companion object {
        @Volatile
        var instance: BickySyncRemoteService? = null
            private set

        val isEnabled: Boolean
            get() = instance != null
    }

    override fun onServiceConnected() {
        super.onServiceConnected()
        instance = this
    }

    override fun onDestroy() {
        if (instance === this) instance = null
        super.onDestroy()
    }

    override fun onAccessibilityEvent(event: AccessibilityEvent?) {}

    override fun onInterrupt() {}

    fun performTap(nx: Double, ny: Double): Boolean {
        val dm: DisplayMetrics = resources.displayMetrics
        val x = (nx.coerceIn(0.0, 1.0) * dm.widthPixels).toFloat()
        val y = (ny.coerceIn(0.0, 1.0) * dm.heightPixels).toFloat()
        val path = Path().apply { moveTo(x, y) }
        val stroke = GestureDescription.StrokeDescription(path, 0, 50)
        return dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    fun performSwipe(nx1: Double, ny1: Double, nx2: Double, ny2: Double, durationMs: Long = 220): Boolean {
        val dm: DisplayMetrics = resources.displayMetrics
        val x1 = (nx1.coerceIn(0.0, 1.0) * dm.widthPixels).toFloat()
        val y1 = (ny1.coerceIn(0.0, 1.0) * dm.heightPixels).toFloat()
        val x2 = (nx2.coerceIn(0.0, 1.0) * dm.widthPixels).toFloat()
        val y2 = (ny2.coerceIn(0.0, 1.0) * dm.heightPixels).toFloat()
        val path = Path().apply {
            moveTo(x1, y1)
            lineTo(x2, y2)
        }
        val stroke = GestureDescription.StrokeDescription(path, 0, durationMs.coerceIn(60, 1200))
        return dispatchGesture(GestureDescription.Builder().addStroke(stroke).build(), null, null)
    }

    fun performKey(key: String): Boolean {
        return when (key) {
            "back" -> performGlobalAction(GLOBAL_ACTION_BACK)
            "home" -> performGlobalAction(GLOBAL_ACTION_HOME)
            "recents" -> performGlobalAction(GLOBAL_ACTION_RECENTS)
            else -> false
        }
    }
}
