package com.touchque.flutter

import android.content.Context
import android.content.pm.ApplicationInfo
import com.touchque.sdk.bridge.TouchqueBridge
import com.touchque.sdk.bridge.TouchqueBridgeException
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/**
 * Moves calls and events between Dart and TouchqueBridge, which does the work.
 * Approvals need the activity to be a FlutterFragmentActivity (BiometricPrompt).
 */
class TouchquePlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler, ActivityAware {
    private lateinit var context: Context
    private lateinit var channel: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        channel = MethodChannel(binding.binaryMessenger, "com.touchque/sdk").also { it.setMethodCallHandler(this) }
        events = EventChannel(binding.binaryMessenger, "com.touchque/sdk/events").also { it.setStreamHandler(this) }
        TouchqueBridge.emit = { name, body ->
            val event = body + ("type" to name)
            listening.toList().forEach { it.sink?.success(event) }
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        events.setStreamHandler(null)
        listening.remove(this)
        sink = null
        scope.cancel()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        if (call.method == "simulateCall" && !debuggable) {
            // A test hook: only a debuggable build may pretend a call is going on.
            result.success(false)
            return
        }
        @Suppress("UNCHECKED_CAST")
        val args = (call.arguments as? Map<String, Any?>).orEmpty()
        scope.launch {
            try {
                result.success(TouchqueBridge.call(context, call.method, args))
            } catch (e: TouchqueBridgeException) {
                result.error(e.code, e.message, null)
            } catch (e: Exception) {
                result.error("unknown", e.message ?: e.toString(), null)
            }
        }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
        listening.add(this)
    }

    override fun onCancel(arguments: Any?) {
        sink = null
        listening.remove(this)
    }

    private val debuggable: Boolean
        get() = (context.applicationInfo.flags and ApplicationInfo.FLAG_DEBUGGABLE) != 0

    override fun onAttachedToActivity(binding: ActivityPluginBinding) = TouchqueBridge.setActivity(binding.activity)

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) = TouchqueBridge.setActivity(binding.activity)

    override fun onDetachedFromActivityForConfigChanges() = TouchqueBridge.setActivity(null)

    override fun onDetachedFromActivity() = TouchqueBridge.setActivity(null)

    private companion object {
        /**
         * TouchqueBridge is one per process, but every Flutter engine (a background
         * one such as firebase_messaging's, add-to-app, FlutterEngineGroup) attaches
         * its own plugin. Events go to each plugin whose Dart side listens, so a
         * second engine cannot take them from the first. Main thread only.
         */
        val listening = mutableSetOf<TouchquePlugin>()
    }
}
