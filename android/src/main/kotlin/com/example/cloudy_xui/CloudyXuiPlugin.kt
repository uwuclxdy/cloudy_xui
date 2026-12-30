// Copyright (c) 2026 uwuclxdy. All rights reserved.
// See the LICENSE file in the repository root for the terms.

package com.example.cloudy_xui

import android.app.Activity
import android.content.pm.ApplicationInfo
import android.graphics.Rect
import android.media.AudioManager
import android.os.Build
import android.util.Log
import android.view.HapticFeedbackConstants
import android.view.View
import android.view.ViewGroup
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.roundToInt

/**
 * The package's Android side: the edge strips a `CloudySideMenu` claims from
 * the system back gesture, set on the activity's FlutterView
 * through `View.setSystemGestureExclusionRects`.
 *
 * Dart sends every strip in the view's logical pixels as one list on the
 * `cloudy_xui` channel; Android holds one list per view and each call
 * replaces it, so an empty list drops them all. A malformed message or a
 * call with no FlutterView to set answers an error, which Dart reports.
 *
 * `impactOnVibrate` on the same channel plays the light impact while the
 * phone's ringer stands on vibrate, and nothing on loud and on silent.
 *
 * What a typing box has to know of the keyboards is [Keyboards]' own.
 */
class CloudyXuiPlugin : FlutterPlugin, ActivityAware, MethodChannel.MethodCallHandler {
    private var channel: MethodChannel? = null
    private var activity: Activity? = null
    private var keyboards: Keyboards? = null

    /** The strips Dart last sent, in logical pixels: set again on a new activity. */
    private var strips: List<List<Double>> = emptyList()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel = MethodChannel(binding.binaryMessenger, "cloudy_xui").also {
            it.setMethodCallHandler(this)
        }
        keyboards = Keyboards(binding.binaryMessenger)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel?.setMethodCallHandler(null)
        channel = null
        keyboards?.close()
        keyboards = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = attach(binding)

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) =
        attach(binding)

    override fun onDetachedFromActivityForConfigChanges() = detach()

    override fun onDetachedFromActivity() = detach()

    private fun detach() {
        keyboards?.detach()
        activity = null
    }

    private fun attach(binding: ActivityPluginBinding) {
        val attached = binding.activity
        activity = attached
        keyboards?.attach(attached)
        if (strips.isEmpty()) return
        // The activity builds its FlutterView after its plugins attach.
        attached.window.decorView.post {
            if (activity === attached) flutterView()?.let { apply(it, strips) }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "setGestureExclusion" -> setGestureExclusion(call, result)
            "impactOnVibrate" -> impactOnVibrate(result)
            else -> result.notImplemented()
        }
    }

    private fun impactOnVibrate(result: MethodChannel.Result) {
        val views = flutterViews()
        val view = views.singleOrNull()
        if (view == null) {
            result.error(
                "no-view",
                "impactOnVibrate found ${views.size} attached FlutterViews in " +
                    "${activity?.javaClass?.name ?: "no activity"}, not one",
                null,
            )
            return
        }
        val audio = view.context.getSystemService(AudioManager::class.java)
        if (audio.ringerMode == AudioManager.RINGER_MODE_VIBRATE) {
            // What Flutter's own light impact plays.
            view.performHapticFeedback(HapticFeedbackConstants.VIRTUAL_KEY)
        }
        result.success(null)
    }

    private fun setGestureExclusion(call: MethodCall, result: MethodChannel.Result) {
        val parsed = parse(call.arguments)
        if (parsed == null) {
            result.error(
                "bad-rects",
                "setGestureExclusion takes {rects: [[left, top, right, bottom], ...]} " +
                    "in finite logical pixels with left <= right and top <= bottom; " +
                    "got ${call.arguments}",
                null,
            )
            return
        }
        strips = parsed
        val views = flutterViews()
        val view = views.singleOrNull()
        if (view == null) {
            result.error(
                "no-view",
                "setGestureExclusion found ${views.size} attached FlutterViews in " +
                    "${activity?.javaClass?.name ?: "no activity"}, not one; " +
                    "the strips apply once an activity shows one",
                null,
            )
            return
        }
        result.success(apply(view, parsed))
    }

    /**
     * Sets [logical] on [view] in its own pixels and returns what Android
     * then holds, each rect as `[left, top, right, bottom]`.
     */
    private fun apply(view: View, logical: List<List<Double>>): List<List<Int>> {
        // Gesture navigation and its exclusions exist from Android 10.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) return emptyList()
        // Flutter's logical pixel is the view's density (FlutterView's
        // device pixel ratio is `getDisplayMetrics().density`).
        val density = view.resources.displayMetrics.density
        view.systemGestureExclusionRects = logical.map { (left, top, right, bottom) ->
            Rect(
                (left * density).roundToInt(),
                (top * density).roundToInt(),
                (right * density).roundToInt(),
                (bottom * density).roundToInt(),
            )
        }
        val held = view.systemGestureExclusionRects.map {
            listOf(it.left, it.top, it.right, it.bottom)
        }
        val debuggable =
            view.context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE != 0
        if (debuggable) {
            Log.d(TAG, "gesture exclusion at density $density: $held")
        }
        return held
    }

    private fun flutterView(): FlutterView? = flutterViews().singleOrNull()

    private fun flutterViews(): List<FlutterView> {
        val root = activity?.window?.decorView ?: return emptyList()
        val found = mutableListOf<FlutterView>()
        fun walk(view: View) {
            if (view is FlutterView) {
                if (view.isAttachedToWindow) found += view
                return
            }
            if (view is ViewGroup) {
                for (i in 0 until view.childCount) walk(view.getChildAt(i))
            }
        }
        walk(root)
        return found
    }

    private companion object {
        const val TAG = "CloudyXui"

        /** The rects in [arguments], or null when any part is malformed. */
        fun parse(arguments: Any?): List<List<Double>>? {
            val rects = (arguments as? Map<*, *>)?.get("rects") as? List<*> ?: return null
            return rects.map { rect ->
                val sides = (rect as? List<*>)?.takeIf { it.size == 4 } ?: return null
                val values = sides.map { side ->
                    (side as? Number)?.toDouble()?.takeIf { it.isFinite() } ?: return null
                }
                if (values[0] > values[2] || values[1] > values[3]) return null
                values
            }
        }
    }
}
