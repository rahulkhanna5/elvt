package com.deltoid.deltoid

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.ContentResolver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import java.time.LocalDateTime
import java.time.LocalTime
import java.time.ZoneId

/**
 * The wake-up alarm for when Deltoid is closed. The phone's clock wakes [AlarmReceiver] and a notification makes the sound,
 * again every minute until the reps are done. The rules are the same as in Alarm in lib/store/models.dart.
 */
object Alarm {
    private const val CHANNEL = "alarm"
    private const val NOTE = 1

    // Readable before the first unlock, so a restart at night does not silence the alarm. It holds nothing personal.
    private fun box(c: Context) = c.createDeviceProtectedStorageContext().getSharedPreferences("alarm", Context.MODE_PRIVATE)
    private fun notes(c: Context) = c.getSystemService(NotificationManager::class.java)
    private fun clock(c: Context) = c.getSystemService(AlarmManager::class.java)

    private class Plan(c: Context) {
        private val b = box(c)
        val on = b.getBoolean("on", false)
        val task: String = b.getString("task", null) ?: "Do your reps"
        private val at: LocalTime = LocalTime.of(b.getInt("hour", 6), b.getInt("minute", 0))
        private val days = b.getString("days", "")!!
        private val done = b.getString("done", "")

        private fun set(d: LocalDateTime) = "${d.dayOfWeek.value}" in days

        /** It rings for 30 minutes at most, once a day. */
        fun due(now: LocalDateTime): Boolean {
            val start = now.toLocalDate().atTime(at)
            return on && set(now) && done != "${now.toLocalDate()}" && now >= start && now < start.plusMinutes(30)
        }

        fun next(now: LocalDateTime) = if (!on) null else (0L..7L).map { now.toLocalDate().plusDays(it).atTime(at) }.firstOrNull { set(it) && it > now }
    }

    fun set(c: Context, a: Map<*, *>) {
        val today = LocalDateTime.now().toLocalDate()
        box(c).edit()
            .putBoolean("on", a["on"] == true).putInt("hour", a["hour"] as Int).putInt("minute", a["minute"] as Int)
            .putString("days", (a["days"] as List<*>).joinToString("")).putString("task", a["task"] as? String)
            .putString("done", if (a["done"] == true) "$today" else "").commit()
        look(c)
    }

    fun due(c: Context) = Plan(c).due(LocalDateTime.now())

    /** Rings if it is time, and asks the phone to wake us for the next look. */
    fun look(c: Context) {
        val now = LocalDateTime.now()
        val plan = Plan(c)
        val due = plan.due(now)
        if (!due) hush(c) else if (!MainActivity.front) ring(c, plan) // in front, the app rings by itself
        val wake = PendingIntent.getBroadcast(c, 0, Intent(c, AlarmReceiver::class.java), PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        val next = (if (due) now.plusMinutes(1) else plan.next(now)) ?: return clock(c).cancel(wake)
        val at = next.atZone(ZoneId.systemDefault()).toInstant().toEpochMilli()
        // Without the permission the phone may be some minutes late. The alarm page asks for it.
        if (exact(c)) clock(c).setAlarmClock(AlarmManager.AlarmClockInfo(at, open(c)), wake) else clock(c).setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, wake)
    }

    fun hush(c: Context) = notes(c).cancel(NOTE)

    fun exact(c: Context) = Build.VERSION.SDK_INT < 31 || clock(c).canScheduleExactAlarms()

    fun fullScreen(c: Context) = Build.VERSION.SDK_INT < 34 || notes(c).canUseFullScreenIntent()

    fun allowed(c: Context): Boolean {
        channel(c)
        return notes(c).areNotificationsEnabled() && notes(c).getNotificationChannel(CHANNEL).importance >= NotificationManager.IMPORTANCE_DEFAULT
    }

    fun loud(c: Context) = c.getSystemService(AudioManager::class.java).let { it.getStreamVolume(AudioManager.STREAM_ALARM) * 3 >= it.getStreamMaxVolume(AudioManager.STREAM_ALARM) }

    private fun open(c: Context) = PendingIntent.getActivity(c, 0, c.packageManager.getLaunchIntentForPackage(c.packageName)!!, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)

    private fun channel(c: Context) = notes(c).createNotificationChannel(NotificationChannel(CHANNEL, "Wake-up alarm", NotificationManager.IMPORTANCE_HIGH).apply {
        description = "Rings at the time you set"
        // On the alarm volume, so a silent phone still rings.
        setSound(Uri.parse("${ContentResolver.SCHEME_ANDROID_RESOURCE}://${c.packageName}/raw/alarm"), AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_ALARM).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build())
        vibrationPattern = longArrayOf(0, 700, 500, 700, 500)
        enableVibration(true)
        lockscreenVisibility = Notification.VISIBILITY_PUBLIC
    })

    private fun ring(c: Context, plan: Plan) {
        channel(c)
        val note = Notification.Builder(c, CHANNEL).setSmallIcon(R.drawable.note).setColor(c.getColor(R.color.icon_back))
            .setContentTitle("Time to get up").setContentText("${plan.task} to stop it. Tap to start.")
            .setCategory(Notification.CATEGORY_ALARM).setVisibility(Notification.VISIBILITY_PUBLIC)
            .setOngoing(true).setTimeoutAfter(5 * 60_000).setContentIntent(open(c)).setFullScreenIntent(open(c), true).build()
        note.flags = note.flags or Notification.FLAG_INSISTENT // keeps sounding until someone does something
        hush(c)
        notes(c).notify(NOTE, note)
    }
}

/** Woken by the clock, a restart, an update, or a change of time or permission. */
class AlarmReceiver : BroadcastReceiver() {
    override fun onReceive(c: Context, i: Intent) = Alarm.look(c)
}
