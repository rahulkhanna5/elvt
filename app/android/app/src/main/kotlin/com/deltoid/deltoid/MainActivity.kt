package com.deltoid.deltoid

import android.Manifest.permission.CAMERA
import android.Manifest.permission.POST_NOTIFICATIONS
import android.content.Intent
import android.content.pm.PackageManager.PERMISSION_GRANTED
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
import android.view.WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED
import android.view.WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        /** True while the app is on screen. It then rings by itself, without a notification. */
        @Volatile var front = false
    }

    private val pose by lazy { PoseCamera(this) }
    private val health by lazy { Health(this) }
    private var camera: ((Boolean) -> Unit)? = null // waiting for an answer to the camera question

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val line = flutterEngine.dartExecutor.binaryMessenger
        flutterEngine.platformViewsController.registry.registerViewFactory("deltoid/camera", pose)
        EventChannel(line, "deltoid/pose").setStreamHandler(pose)
        MethodChannel(line, "deltoid/camera").setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> askCamera { ok -> if (ok) pose.start(result::success) else result.success("Allow the camera for Deltoid in the phone’s settings, then try again.") }
                "stop" -> result.success(null).also { pose.stop() }
                else -> result.notImplemented()
            }
        }
        MethodChannel(line, "deltoid/health").setMethodCallHandler { call, result ->
            when (call.method) {
                "state" -> health.state(result::success)
                "ask" -> health.ask(result::success)
                "read" -> health.read(result::success)
                "manage" -> result.success(null).also { health.manage() }
                else -> result.notImplemented()
            }
        }
        MethodChannel(line, "deltoid/alarm").setMethodCallHandler { call, result ->
            result.success(when (call.method) {
                "awake" -> if (call.arguments == true) window.addFlags(FLAG_KEEP_SCREEN_ON) else window.clearFlags(FLAG_KEEP_SCREEN_ON)
                "set" -> Alarm.set(this, call.arguments as Map<*, *>).also { overLock() }
                "hush" -> Alarm.hush(this)
                "check" -> mapOf("notes" to Alarm.allowed(this), "exact" to Alarm.exact(this), "full" to Alarm.fullScreen(this), "loud" to Alarm.loud(this))
                "allow" -> allow(call.arguments as String)
                else -> return@setMethodCallHandler result.notImplemented()
            }.let { it as? Map<*, *> })
        }
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        overLock()
    }

    override fun onResume() {
        super.onResume()
        front = true
        overLock()
    }

    override fun onPause() {
        front = false
        super.onPause()
    }

    override fun onDestroy() {
        pose.close()
        health.close()
        super.onDestroy()
    }

    private fun askCamera(done: (Boolean) -> Unit) {
        if (checkSelfPermission(CAMERA) == PERMISSION_GRANTED) return done(true)
        camera?.invoke(false)
        camera = done
        requestPermissions(arrayOf(CAMERA), 72)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == 72) camera?.also { camera = null }?.invoke(grantResults.firstOrNull() == PERMISSION_GRANTED)
        if (requestCode == Health.ASK) health.answered()
    }

    @Deprecated("The newer way needs a different kind of activity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == Health.ASK) health.answered()
    }

    /** Only a ringing alarm may show over the lock screen. */
    private fun overLock() {
        val due = Alarm.due(this)
        if (Build.VERSION.SDK_INT >= 27) {
            setShowWhenLocked(due)
            setTurnScreenOn(due)
        } else if (due) window.addFlags(FLAG_SHOW_WHEN_LOCKED or FLAG_TURN_SCREEN_ON) else window.clearFlags(FLAG_SHOW_WHEN_LOCKED or FLAG_TURN_SCREEN_ON)
    }

    /** Asks for one permission, or opens the settings page where it can be given. */
    private fun allow(what: String) {
        val me = Uri.parse("package:$packageName")
        if (what == "notes" && Build.VERSION.SDK_INT >= 33 && checkSelfPermission(POST_NOTIFICATIONS) != PERMISSION_GRANTED) {
            val asked = getPreferences(MODE_PRIVATE)
            // Android shows the question twice at most. After that only the settings page helps.
            if (!asked.getBoolean("notes", false) || shouldShowRequestPermissionRationale(POST_NOTIFICATIONS)) {
                asked.edit().putBoolean("notes", true).apply()
                return requestPermissions(arrayOf(POST_NOTIFICATIONS), 71)
            }
        }
        startActivity(when {
            what == "exact" && Build.VERSION.SDK_INT >= 31 -> Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, me)
            what == "full" && Build.VERSION.SDK_INT >= 34 -> Intent(Settings.ACTION_MANAGE_APP_USE_FULL_SCREEN_INTENT, me)
            else -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        })
    }
}
