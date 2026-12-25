// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

package com.example.cloudy_xui

import android.app.Activity
import android.content.Context
import android.content.pm.ApplicationInfo
import android.content.res.Configuration
import android.os.Build
import android.provider.Settings
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.view.WindowInsets
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/**
 * Tells a typing box what this machine is written on: whether a hardware
 * keyboard takes the place of the one on the screen, and whether that one is
 * there, with the height it is going to have. Android gives the windows that
 * height before the keyboard sets out.
 *
 * Dart asks once with `watch` on `cloudy_xui/keyboard` and hears `changed` with
 * the same map from then on, only when something in it is another one.
 */
internal class Keyboards(messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "cloudy_xui/keyboard")
    private var activity: Activity? = null
    private var ear: Ear? = null
    private var watched = false
    private var told: Map<String, Any?>? = null

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "watch") {
                watched = true
                listen()
                val now = state()
                told = now
                result.success(now)
            } else {
                result.notImplemented()
            }
        }
    }

    fun attach(to: Activity) {
        activity = to
        if (watched) listen()
    }

    fun detach() {
        ear?.let { (it.parent as? ViewGroup)?.removeView(it) }
        ear = null
        activity = null
    }

    fun close() {
        detach()
        channel.setMethodCallHandler(null)
    }

    // The activity sets its content after its plugins attach, and that takes out
    // whatever stood there before.
    private fun listen() {
        val here = activity ?: return
        here.window.decorView.post {
            if (activity !== here || ear?.isAttachedToWindow == true) return@post
            val content = here.findViewById<ViewGroup>(android.R.id.content) ?: return@post
            ear = Ear(here).also {
                content.addView(it, ViewGroup.LayoutParams(0, 0))
                it.requestApplyInsets()
            }
            tell()
        }
    }

    private fun tell() {
        val now = state()
        if (now == told) return
        told = now
        channel.invokeMethod("changed", now)
        val debuggable = activity?.applicationInfo
            ?.let { it.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0 } ?: false
        if (debuggable) Log.d("CloudyXui", "keyboard: $now")
    }

    /**
     * `keys`: whether a hardware keyboard is in use, null when nobody knows.
     * `shows`: whether the one on the screen is there or on its way.
     * `height`: how high that one stands in the end, in physical pixels; 0 for
     * one that floats.
     */
    private fun state(): Map<String, Any?> {
        val here = activity
            ?: return mapOf("keys" to null, "shows" to false, "height" to 0)
        var shows = false
        var height = 0
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            here.window.decorView.rootWindowInsets?.let {
                shows = it.isVisible(WindowInsets.Type.ime())
                if (shows) height = it.getInsets(WindowInsets.Type.ime()).bottom
            }
        }
        return mapOf("keys" to usesKeys(here), "shows" to shows, "height" to height)
    }

    // The question an input method asks itself before it draws its keyboard
    // (InputMethodService.onEvaluateInputViewShown).
    private fun usesKeys(here: Activity): Boolean? {
        val config = here.resources.configuration
        val out = config.keyboard != Configuration.KEYBOARD_NOKEYS &&
            config.hardKeyboardHidden != Configuration.HARDKEYBOARDHIDDEN_YES
        if (!out) return false
        return try {
            Settings.Secure.getInt(here.contentResolver, BOTH, 0) == 0
        } catch (_: SecurityException) {
            null
        }
    }

    /**
     * Stands beside the FlutterView and hears what every view is told, so that
     * neither that view nor the app has to give up a listener. It has no size,
     * draws nothing, and nothing ever finds it.
     */
    private inner class Ear(context: Context) : View(context) {
        init {
            setWillNotDraw(true)
            isFocusable = false
            importantForAccessibility = IMPORTANT_FOR_ACCESSIBILITY_NO_HIDE_DESCENDANTS
        }

        override fun onApplyWindowInsets(insets: WindowInsets): WindowInsets {
            tell()
            return insets
        }

        override fun onConfigurationChanged(newConfig: Configuration?) {
            super.onConfigurationChanged(newConfig)
            tell()
        }

        // Back from the settings, where both keyboards at once are allowed.
        override fun onWindowFocusChanged(hasWindowFocus: Boolean) {
            super.onWindowFocusChanged(hasWindowFocus)
            if (hasWindowFocus) tell()
        }
    }

    private companion object {
        /** "Show the on-screen keyboard while a physical one is in use". */
        const val BOTH = "show_ime_with_hard_keyboard"
    }
}
