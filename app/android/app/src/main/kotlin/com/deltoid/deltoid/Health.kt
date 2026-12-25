package com.deltoid.deltoid

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.util.Log
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.PermissionController
import androidx.health.connect.client.aggregate.AggregateMetric
import androidx.health.connect.client.permission.HealthPermission
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.Record
import androidx.health.connect.client.records.RestingHeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.metadata.DataOrigin
import androidx.health.connect.client.request.AggregateRequest
import androidx.health.connect.client.request.ReadRecordsRequest
import androidx.health.connect.client.time.TimeRangeFilter
import androidx.health.connect.client.units.Length
import java.time.Duration
import java.time.Instant
import java.time.LocalDate
import java.time.ZoneId
import kotlin.reflect.KClass
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.MainScope
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch

/** Sleep, steps, resting pulse and runs that a watch or another app saved in Health Connect. It only reads, and only while a page asks. */
class Health(private val activity: MainActivity) {
    private val scope = MainScope()
    private val client by lazy { HealthConnectClient.getOrCreate(activity) }
    private var asked: ((String) -> Unit)? = null

    private fun may(kind: KClass<out Record>) = HealthPermission.getReadPermission(kind)
    private val wants = setOf(SleepSessionRecord::class, StepsRecord::class, RestingHeartRateRecord::class, ExerciseSessionRecord::class, DistanceRecord::class).map(::may).toSet()
    private suspend fun has() = client.permissionController.getGrantedPermissions() intersect wants

    /** none: this phone cannot. install: Health Connect is missing or old. ask: not allowed yet. ok: allowed at least in part. */
    fun state(done: (String) -> Unit) {
        when (HealthConnectClient.getSdkStatus(activity)) {
            HealthConnectClient.SDK_AVAILABLE -> scope.launch { done(when (orNull { has() }?.isEmpty()) { null -> "none"; true -> "ask"; false -> "ok" }) }
            HealthConnectClient.SDK_UNAVAILABLE_PROVIDER_UPDATE_REQUIRED -> done("install")
            else -> done("none")
        }
    }

    fun ask(done: (String) -> Unit) {
        asked = done
        // Part of Android itself from 14 on. Before that it is an app with its own question page.
        if (Build.VERSION.SDK_INT >= 34) activity.requestPermissions(wants.toTypedArray(), ASK)
        else activity.startActivityForResult(PermissionController.createRequestPermissionResultContract().createIntent(activity, wants), ASK)
    }

    fun answered() = asked?.also { asked = null }?.let(::state)

    /** Health Connect's own page, where every permission can be taken back. */
    fun manage() = activity.startActivity(if (HealthConnectClient.getSdkStatus(activity) == HealthConnectClient.SDK_AVAILABLE) Intent(HealthConnectClient.ACTION_HEALTH_CONNECT_SETTINGS) else Intent(Intent.ACTION_VIEW, Uri.parse("market://details?id=com.google.android.apps.healthdata")))

    fun read(done: (Map<String, Any?>) -> Unit) {
        scope.launch {
            val zone = ZoneId.systemDefault()
            val now = Instant.now()
            val today = LocalDate.now().atStartOfDay(zone)
            val has = orNull { has() } ?: emptySet()

            /**
             * Android's own total. It leaves out apps that are not on the person's priority list, so without a total the records are added up here.
             * That takes the most any one app saved, because a phone and a watch often save the same thing.
             */
            suspend fun <T : Comparable<T>, R : Record> sum(metric: AggregateMetric<T>, kind: KClass<R>, from: Instant, to: Instant, by: Set<DataOrigin> = emptySet(), add: (List<R>) -> T): T? {
                if (may(kind) !in has) return null
                val span = TimeRangeFilter.between(from, to)
                return orNull { client.aggregate(AggregateRequest(setOf(metric), span, by))[metric] }
                    ?: orNull { client.readRecords(ReadRecordsRequest(kind, span, by, pageSize = 5000)).records.groupBy { it.metadata.dataOrigin }.values.maxOfOrNull(add) }
            }

            val sleep = sum(SleepSessionRecord.SLEEP_DURATION_TOTAL, SleepSessionRecord::class, today.minusHours(6).toInstant(), now) { it.fold(Duration.ZERO) { all, s -> all + asleep(s) } }
            val steps = sum(StepsRecord.COUNT_TOTAL, StepsRecord::class, today.minusDays(1).toInstant(), today.toInstant()) { it.sumOf(StepsRecord::count) }
            val pulse = sum(RestingHeartRateRecord.BPM_AVG, RestingHeartRateRecord::class, today.minusDays(1).toInstant(), now) { it.map(RestingHeartRateRecord::beatsPerMinute).average().toLong() }
            val runs = if (may(ExerciseSessionRecord::class) !in has) emptyList() else orNull {
                client.readRecords(ReadRecordsRequest(ExerciseSessionRecord::class, TimeRangeFilter.between(now.minus(Duration.ofDays(14)), now), ascendingOrder = false, pageSize = 60)).records
            } ?: emptyList()

            done(mapOf(
                "sleep" to sleep?.toMinutes()?.div(60.0), "steps" to steps, "pulse" to pulse,
                "runs" to runs.filter { it.exerciseType in kinds }.mapNotNull { r ->
                    sum(DistanceRecord.DISTANCE_TOTAL, DistanceRecord::class, r.startTime, r.endTime, setOf(r.metadata.dataOrigin)) { Length.meters(it.sumOf { d -> d.distance.inMeters }) }?.let {
                        mapOf("at" to r.startTime.toEpochMilli(), "km" to it.inKilometers, "seconds" to Duration.between(r.startTime, r.endTime).seconds, "walk" to (r.exerciseType == ExerciseSessionRecord.EXERCISE_TYPE_WALKING))
                    }
                },
            ))
        }
    }

    /** A page still fills in with the rest when Health Connect refuses one thing. The reason goes to the phone's own log, never the data. */
    private suspend fun <T> orNull(ask: suspend () -> T): T? = try { ask() } catch (e: CancellationException) { throw e } catch (e: Exception) { null.also { Log.w("Deltoid", "Health Connect refused", e) } }

    /** Time in bed without the time awake. */
    private fun asleep(s: SleepSessionRecord) = s.stages.filter { it.stage in awake }.fold(Duration.between(s.startTime, s.endTime)) { left, x -> left - Duration.between(x.startTime, x.endTime) }

    fun close() = scope.cancel()

    companion object {
        const val ASK = 73
        private val awake = setOf(SleepSessionRecord.STAGE_TYPE_AWAKE, SleepSessionRecord.STAGE_TYPE_AWAKE_IN_BED, SleepSessionRecord.STAGE_TYPE_OUT_OF_BED)
        private val kinds = setOf(ExerciseSessionRecord.EXERCISE_TYPE_RUNNING, ExerciseSessionRecord.EXERCISE_TYPE_RUNNING_TREADMILL, ExerciseSessionRecord.EXERCISE_TYPE_WALKING)
    }
}

/** Health Connect links here to show why Deltoid asks. */
class PrivacyActivity : android.app.Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        startActivity(Intent(Intent.ACTION_VIEW, Uri.parse("https://deltoid-app.vercel.app/privacy#watch")))
        finish()
    }
}
