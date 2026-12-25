package com.deltoid.deltoid

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import androidx.health.connect.client.HealthConnectClient
import androidx.health.connect.client.records.DistanceRecord
import androidx.health.connect.client.records.ExerciseSessionRecord
import androidx.health.connect.client.records.RestingHeartRateRecord
import androidx.health.connect.client.records.SleepSessionRecord
import androidx.health.connect.client.records.StepsRecord
import androidx.health.connect.client.records.metadata.Metadata
import androidx.health.connect.client.units.Length
import androidx.test.core.app.ActivityScenario
import androidx.test.ext.junit.runners.AndroidJUnit4
import androidx.test.platform.app.InstrumentationRegistry
import java.time.LocalDate
import java.time.ZoneId
import java.time.ZonedDateTime
import java.util.concurrent.CountDownLatch
import java.util.concurrent.TimeUnit
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith

/** Runs on an Android phone, real or pretend. The people in the pictures are drawings. */
@RunWith(AndroidJUnit4::class)
class PhoneTest {
    private val test = InstrumentationRegistry.getInstrumentation()
    private val app = test.targetContext

    @Test
    fun theCameraCounterFindsABody() {
        var ms = 0L
        fun PoseFinder.look(name: String): Map<String, List<Double>> {
            val picture = test.context.assets.open("$name.jpg").use(BitmapFactory::decodeStream)
            repeat(8) { ms += 40; find(picture, ms) } // it follows the body from picture to picture
            ms += 40
            return find(picture, ms)
        }
        PoseFinder(app).use {
            val up = it.look("standing")
            assertEquals(13, up.size)
            for ((joint, x, y) in listOf(Triple("nose", 242, 102), Triple("shoulderL", 301, 185), Triple("hipL", 272, 342), Triple("kneeL", 278, 427), Triple("ankleL", 278, 558))) {
                assertEquals("$joint across", x.toDouble(), up.getValue(joint)[0], 25.0)
                assertEquals("$joint down", y.toDouble(), up.getValue(joint)[1], 25.0)
                assertTrue("$joint is sure", up.getValue(joint)[2] > .7)
            }
            val down = it.look("squatting")
            assertTrue("the hips drop in a squat", down.getValue("hipL")[1] - up.getValue("hipL")[1] > 60)
            assertTrue("and further in a low one", it.look("low").getValue("hipL")[1] - down.getValue("hipL")[1] > 20)
        }
        PoseFinder(app).use { assertTrue("nobody in an empty room", it.find(Bitmap.createBitmap(480, 640, Bitmap.Config.ARGB_8888).apply { eraseColor(0xFFC8D0D4.toInt()) }, 1).isEmpty()) }
    }

    @Test
    fun aWatchFillsInTheLog() {
        for (kind in listOf("SLEEP", "STEPS", "RESTING_HEART_RATE", "EXERCISE", "DISTANCE")) for (way in listOf("READ", "WRITE")) {
            test.uiAutomation.grantRuntimePermission(app.packageName, "android.permission.health.${way}_$kind")
        }
        val today = LocalDate.now().atStartOfDay(ZoneId.systemDefault())
        val yesterday = today.minusDays(1)
        val note = Metadata.manualEntry()
        fun ZonedDateTime.t() = toInstant()
        val run = yesterday.plusHours(6)
        val end = run.plusMinutes(32)
        runBlocking {
            HealthConnectClient.getOrCreate(app).insertRecords(listOf(
                SleepSessionRecord(startTime = today.minusHours(5).t(), startZoneOffset = null, endTime = today.minusMinutes(30).t(), endZoneOffset = null, metadata = note),
                StepsRecord(startTime = yesterday.plusHours(9).t(), startZoneOffset = null, endTime = yesterday.plusHours(10).t(), endZoneOffset = null, count = 8123, metadata = note),
                RestingHeartRateRecord(time = yesterday.plusHours(7).t(), zoneOffset = null, beatsPerMinute = 54, metadata = note),
                ExerciseSessionRecord(startTime = run.t(), startZoneOffset = null, endTime = end.t(), endZoneOffset = null, metadata = note, exerciseType = ExerciseSessionRecord.EXERCISE_TYPE_RUNNING),
                DistanceRecord(startTime = run.t(), startZoneOffset = null, endTime = end.t(), endZoneOffset = null, distance = Length.kilometers(5.4), metadata = note),
            ))
        }
        var state = ""
        var got: Map<String, Any?> = emptyMap()
        val done = CountDownLatch(2)
        ActivityScenario.launch(MainActivity::class.java).use { screen ->
            screen.onActivity { a ->
                val health = Health(a)
                health.state { state = it; done.countDown() }
                health.read { got = it; done.countDown() }
            }
            assertTrue("Health Connect answers", done.await(20, TimeUnit.SECONDS))
        }
        assertEquals("ok", state)
        assertEquals("all of it arrived: $got", setOf("sleep", "steps", "pulse", "runs"), got.filterValues { it != null }.keys)
        assertEquals(4.5, got["sleep"] as Double, .01)
        assertEquals(8123L, got["steps"])
        assertEquals(54L, got["pulse"])
        val found = (got["runs"] as List<*>).single() as Map<*, *>
        assertEquals(run.toInstant().toEpochMilli(), found["at"])
        assertEquals(5.4, found["km"] as Double, .001)
        assertEquals(32 * 60L, found["seconds"])
        assertEquals(false, found["walk"])
    }
}
