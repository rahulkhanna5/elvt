package com.deltoid.deltoid

import android.content.Context
import android.graphics.Bitmap
import android.os.SystemClock
import android.util.Log
import android.view.View
import android.view.ViewGroup
import android.widget.FrameLayout
import androidx.camera.core.AspectRatio
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.Preview
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.view.PreviewView
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker
import com.google.mediapipe.tasks.vision.poselandmarker.PoseLandmarker.PoseLandmarkerOptions
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.Executors

/** Finds body joints in a picture, on the phone, with a model that ships inside the app. */
class PoseFinder(c: Context) : AutoCloseable {
    private val finder = PoseLandmarker.createFromOptions(c, PoseLandmarkerOptions.builder().setBaseOptions(BaseOptions.builder().setModelAssetPath("pose_landmarker_lite.task").build()).setRunningMode(RunningMode.VIDEO).setNumPoses(1).build())

    /** Every joint it can see, as x, y in pixels and how sure it is from 0 to 1. */
    fun find(picture: Bitmap, ms: Long): Map<String, List<Double>> {
        val body = finder.detectForVideo(BitmapImageBuilder(picture).build(), ms).landmarks().firstOrNull() ?: return emptyMap()
        return joints.entries.associate { (i, name) -> name to body[i].let { listOf(it.x() * picture.width.toDouble(), it.y() * picture.height.toDouble(), it.visibility().orElse(1f).toDouble()) } }
    }

    override fun close() = finder.close()

    private companion object {
        val joints = mapOf(0 to "nose", 11 to "shoulderL", 12 to "shoulderR", 13 to "elbowL", 14 to "elbowR", 15 to "wristL", 16 to "wristR", 23 to "hipL", 24 to "hipR", 25 to "kneeL", 26 to "kneeR", 27 to "ankleL", 28 to "ankleR")
    }
}

/** The camera for the rep counter. No picture is saved or sent. */
class PoseCamera(private val activity: MainActivity) : PlatformViewFactory(StandardMessageCodec.INSTANCE), EventChannel.StreamHandler {
    private val work = Executors.newSingleThreadExecutor()
    private var finder: PoseFinder? = null // touched on [work] only
    private var camera: ProcessCameraProvider? = null
    private var sink: EventChannel.EventSink? = null
    private val screen by lazy { PreviewView(activity).apply { implementationMode = PreviewView.ImplementationMode.COMPATIBLE } }
    private var wanted = false
    private var seen = false // touched on [work] only

    /** Calls [done] with what went wrong in plain words, or null. */
    fun start(done: (String?) -> Unit) {
        wanted = true
        work.execute {
            try {
                if (finder == null) finder = PoseFinder(activity)
                activity.runOnUiThread { open(done) }
            } catch (e: Throwable) { // a processor the library was not built for ends up here too
                Log.w("Deltoid", "No camera counter", e)
                activity.runOnUiThread { done("This phone cannot run the camera counter.") }
            }
        }
    }

    private fun open(done: (String?) -> Unit) {
        val getting = ProcessCameraProvider.getInstance(activity)
        getting.addListener({
            if (!wanted) return@addListener done(null)
            try {
                val cameras = getting.get().also { camera = it }
                val face = listOf(CameraSelector.DEFAULT_FRONT_CAMERA, CameraSelector.DEFAULT_BACK_CAMERA).firstOrNull(cameras::hasCamera) ?: return@addListener done("No camera was found.")
                val shape = ResolutionSelector.Builder().setAspectRatioStrategy(AspectRatioStrategy(AspectRatio.RATIO_4_3, AspectRatioStrategy.FALLBACK_RULE_AUTO)).build()
                val preview = Preview.Builder().setResolutionSelector(shape).build().apply { surfaceProvider = screen.surfaceProvider }
                val frames = ImageAnalysis.Builder().setResolutionSelector(shape).setOutputImageFormat(ImageAnalysis.OUTPUT_IMAGE_FORMAT_RGBA_8888).setOutputImageRotationEnabled(true).build()
                frames.setAnalyzer(work) { read(it, frames) }
                cameras.unbindAll()
                cameras.bindToLifecycle(activity, face, preview, frames)
                screen.previewStreamState.removeObservers(activity)
                screen.previewStreamState.observe(activity) { Log.i("Deltoid", "Camera on screen: $it") }
                done(null)
            } catch (e: Exception) {
                Log.w("Deltoid", "No camera", e)
                done("The camera is busy in another app. Close it and try again.")
            }
        }, activity.mainExecutor)
    }

    fun stop() {
        wanted = false
        camera?.unbindAll()
        work.execute { finder?.close(); finder = null; seen = false }
    }

    fun close() {
        stop()
        work.shutdown()
    }

    private fun read(image: ImageProxy, frames: ImageAnalysis) = image.use {
        @Suppress("DEPRECATION") // the newer way needs Android 11
        frames.targetRotation = activity.windowManager.defaultDisplay.rotation
        val ms = SystemClock.uptimeMillis()
        val picture = it.toBitmap()
        val found = finder?.find(picture, ms) ?: return@use
        if (!seen) Log.i("Deltoid", "Camera pictures arrive, ${picture.width} by ${picture.height}").also { seen = true }
        val frame = mapOf("w" to picture.width.toDouble(), "h" to picture.height.toDouble(), "t" to ms, "p" to found)
        activity.runOnUiThread { sink?.success(frame) }
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) { sink = events }
    override fun onCancel(arguments: Any?) { sink = null }

    /** A frame of its own for each page, because Flutter asks for the view again and again and drops old pages late. The one camera picture moves in. */
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
        val place = FrameLayout(context)
        (screen.parent as? ViewGroup)?.removeView(screen)
        place.addView(screen)
        return object : PlatformView {
            override fun getView(): View = place
            override fun dispose() = place.removeAllViews()
        }
    }
}
