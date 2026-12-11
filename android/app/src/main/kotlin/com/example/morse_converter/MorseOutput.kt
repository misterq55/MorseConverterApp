package com.example.morse_converter

import android.app.Activity
import android.content.Context
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CameraManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.SystemClock
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import android.view.WindowManager
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import kotlin.math.PI
import kotlin.math.min
import kotlin.math.sin

/**
 * Plays a Morse on/off pattern on sound, vibration, and the torch.
 * The screen flash is drawn by Flutter.
 */
class MorseOutput(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {

    private val channel = MethodChannel(messenger, "morse_converter/output")
    private val vibrator: Vibrator? = findVibrator()
    private val cameraManager =
        activity.getSystemService(Context.CAMERA_SERVICE) as CameraManager?
    private val torchId: String? = findTorch()
    private val torchThread = HandlerThread("MorseTorch").apply { start() }
    private val torchHandler = Handler(torchThread.looper)
    private var tone: ToneThread? = null

    init {
        channel.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "capabilities" -> result.success(
                mapOf("vibration" to (vibrator != null), "torch" to (torchId != null)),
            )
            "play" -> {
                val pattern = call.argument<List<Number>>("pattern")
                    ?.map { it.toLong() }?.toLongArray() ?: LongArray(0)
                stop()
                if (pattern.isNotEmpty()) {
                    keepScreenOn(true)
                    if (call.argument<Boolean>("vibration") == true) vibrate(pattern)
                    if (call.argument<Boolean>("torch") == true) flashTorch(pattern)
                    if (call.argument<Boolean>("sound") == true) {
                        tone = ToneThread(pattern).also { it.start() }
                    }
                }
                result.success(null)
            }
            "finish" -> {
                // The pattern has ended; let buffered sound drain on its own.
                keepScreenOn(false)
                result.success(null)
            }
            "stop" -> {
                stop()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        stop()
        torchThread.quitSafely()
    }

    private fun stop() {
        tone?.cancel()
        tone = null
        vibrator?.cancel()
        torchHandler.removeCallbacksAndMessages(null)
        torchHandler.post { setTorch(false) }
        keepScreenOn(false)
    }

    private fun keepScreenOn(on: Boolean) {
        activity.runOnUiThread {
            if (on) {
                activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            } else {
                activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }

    private fun vibrate(pattern: LongArray) {
        val vibrator = vibrator ?: return
        // Vibrator patterns start with an off delay.
        val timings = longArrayOf(0) + pattern
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            vibrator.vibrate(VibrationEffect.createWaveform(timings, -1))
        } else {
            @Suppress("DEPRECATION")
            vibrator.vibrate(timings, -1)
        }
    }

    private fun flashTorch(pattern: LongArray) {
        if (torchId == null) return
        var at = SystemClock.uptimeMillis()
        pattern.forEachIndexed { index, length ->
            val on = index % 2 == 0
            torchHandler.postAtTime({ setTorch(on) }, at)
            at += length
        }
        torchHandler.postAtTime({ setTorch(false) }, at)
    }

    private fun setTorch(on: Boolean) {
        val id = torchId ?: return
        try {
            cameraManager?.setTorchMode(id, on)
        } catch (e: Exception) {
            Log.w(TAG, "Could not set torch", e)
        }
    }

    private fun findVibrator(): Vibrator? {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (activity.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as VibratorManager?)
                ?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            activity.getSystemService(Context.VIBRATOR_SERVICE) as Vibrator?
        }
        return vibrator?.takeIf { it.hasVibrator() }
    }

    private fun findTorch(): String? = try {
        cameraManager?.cameraIdList?.firstOrNull { id ->
            cameraManager.getCameraCharacteristics(id)
                .get(CameraCharacteristics.FLASH_INFO_AVAILABLE) == true
        }
    } catch (e: Exception) {
        Log.w(TAG, "Could not find torch", e)
        null
    }

    /** Streams a sine tone for the on parts and silence for the off parts. */
    private class ToneThread(private val pattern: LongArray) : Thread("MorseTone") {
        @Volatile private var running = true
        private val track: AudioTrack

        init {
            val bufferSize = AudioTrack.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_OUT_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
            )
            track = AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_MEDIA)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                        .build(),
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setSampleRate(SAMPLE_RATE)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .build(),
                )
                .setBufferSizeInBytes(bufferSize)
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
        }

        fun cancel() {
            running = false
            try {
                track.pause()
                track.flush()
            } catch (e: IllegalStateException) {
                Log.w(TAG, "Could not stop tone", e)
            }
        }

        override fun run() {
            try {
                track.play()
                val chunk = ShortArray(CHUNK_SAMPLES)
                var written = 0L
                for ((index, length) in pattern.withIndex()) {
                    val on = index % 2 == 0
                    val samples = (length * SAMPLE_RATE / 1000).toInt()
                    var offset = 0
                    while (offset < samples) {
                        if (!running) return
                        val count = min(CHUNK_SAMPLES, samples - offset)
                        for (i in 0 until count) {
                            chunk[i] = if (on) sample(offset + i, samples) else 0
                        }
                        track.write(chunk, 0, count)
                        offset += count
                    }
                    written += samples
                }
                track.stop()
                // stop() plays out the buffer; wait for it before releasing.
                while (running && track.playbackHeadPosition < written) {
                    sleep(20)
                }
            } catch (e: Exception) {
                Log.w(TAG, "Tone playback failed", e)
            } finally {
                track.release()
            }
        }

        private fun sample(index: Int, total: Int): Short {
            // Short fades avoid clicks at the start and end of each beep.
            val fade = min(1.0, min(index, total - index).toDouble() / FADE_SAMPLES)
            val value = sin(2 * PI * TONE_HZ * index / SAMPLE_RATE) * fade * VOLUME
            return (value * Short.MAX_VALUE).toInt().toShort()
        }
    }

    private companion object {
        const val TAG = "MorseOutput"
        const val SAMPLE_RATE = 44100
        const val TONE_HZ = 700.0
        const val VOLUME = 0.6
        const val FADE_SAMPLES = SAMPLE_RATE * 5 / 1000
        const val CHUNK_SAMPLES = 1024
    }
}
