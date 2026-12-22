package dev.tactilekit.tactile_kit

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledExecutorService
import java.util.concurrent.TimeUnit
import kotlin.math.PI
import kotlin.math.exp
import kotlin.math.roundToInt
import kotlin.math.sin

/**
 * Native Android tactile engine for tactile_kit providing:
 * 1. Calibrated [VibrationEffect] haptics across both LRA and ERM actuators.
 * 2. Non-blocking, zero-asset procedural PCM micro-audio via [AudioTrack]
 *    (`USAGE_ASSISTANCE_SONIFICATION`) with bounded concurrency and guaranteed
 *    native resource cleanup.
 */
class TactileKitPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private var hapticChannel: MethodChannel? = null
    private var soundChannel: MethodChannel? = null
    @Volatile
    private var audioExecutor: ScheduledExecutorService? = null
    private var cachedVibrator: Vibrator? = null
    private var cachedHasVibrator: Boolean = false
    private var cachedHasAmplitudeControl: Boolean = false
    private var cachedHasVibratePermission: Boolean = false

    private val audioAttributes: AudioAttributes by lazy {
        AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
            .build()
    }
    private val audioFormat: AudioFormat by lazy {
        AudioFormat.Builder()
            .setSampleRate(SAMPLE_RATE)
            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
            .build()
    }

    private val pcmCache = ConcurrentHashMap<String, ShortArray>()
    private val activeTracks = ConcurrentHashMap.newKeySet<AudioTrack>()

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        val vibrator = resolveVibrator(binding.applicationContext)
        cachedVibrator = vibrator
        cachedHasVibrator = try {
            vibrator?.hasVibrator() == true
        } catch (_: Exception) {
            false
        }
        cachedHasAmplitudeControl = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            try {
                vibrator?.hasAmplitudeControl() == true
            } catch (_: Exception) {
                false
            }
        } else {
            false
        }
        cachedHasVibratePermission = try {
            binding.applicationContext.checkSelfPermission(Manifest.permission.VIBRATE) ==
                PackageManager.PERMISSION_GRANTED
        } catch (_: Exception) {
            true
        }
        audioExecutor = Executors.newScheduledThreadPool(2) { runnable ->
            Thread(runnable, "tactile-kit-audio").apply { isDaemon = true }
        }

        hapticChannel = MethodChannel(binding.binaryMessenger, "dev.tactilekit/haptics").also {
            it.setMethodCallHandler(this)
        }
        soundChannel = MethodChannel(binding.binaryMessenger, "dev.tactilekit/sound").also {
            it.setMethodCallHandler(this)
        }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        hapticChannel?.setMethodCallHandler(null)
        soundChannel?.setMethodCallHandler(null)
        hapticChannel = null
        soundChannel = null
        cachedVibrator = null
        cachedHasVibrator = false
        cachedHasAmplitudeControl = false
        cachedHasVibratePermission = false

        audioExecutor?.shutdownNow()
        audioExecutor = null

        for (track in activeTracks) {
            safeReleaseTrack(track)
        }
        activeTracks.clear()
        pcmCache.clear()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "trigger" -> {
                val event = call.argument<String>("event") ?: "none"
                val rawIntensity = call.argument<Double>("intensity") ?: 1.0
                if (event == "none" || !rawIntensity.isFinite() || rawIntensity <= 0.0) {
                    result.success(true)
                    return
                }
                val intensity = rawIntensity.coerceIn(0.0, 1.0).toFloat()
                result.success(triggerHaptic(event, intensity))
            }
            "play" -> {
                val event = call.argument<String>("event") ?: "none"
                val rawVolume = call.argument<Double>("volume") ?: 1.0
                if (event == "none" || !rawVolume.isFinite() || rawVolume <= 0.0) {
                    result.success(true)
                    return
                }
                val volume = rawVolume.coerceIn(0.0, 1.0).toFloat()
                playMicroSound(event, volume)
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun resolveVibrator(context: Context): Vibrator? {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            val manager = context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
            manager?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
    }

    private fun triggerHaptic(event: String, intensity: Float): Boolean {
        val vibrator = cachedVibrator ?: return false
        if (!cachedHasVibrator || !cachedHasVibratePermission) return false
        val executor = audioExecutor
        if (executor == null || executor.isShutdown) return false

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) {
            executor.execute {
                try {
                    @Suppress("DEPRECATION")
                    when (event) {
                        "tick" -> vibrator.vibrate(20L)
                        "tap" -> vibrator.vibrate(28L)
                        "thud" -> vibrator.vibrate(52L)
                        "confirm" -> vibrator.vibrate(longArrayOf(0L, 26L, 65L, 45L), -1)
                        "error" -> vibrator.vibrate(longArrayOf(0L, 34L, 55L, 34L, 55L, 52L), -1)
                    }
                } catch (e: SecurityException) {
                    Log.w(TAG, "VIBRATE permission denied for event=$event", e)
                } catch (e: Exception) {
                    Log.w(TAG, "Haptic trigger failed for event=$event", e)
                }
            }
            return event == "tick" || event == "tap" || event == "thud" ||
                event == "confirm" || event == "error"
        }

        val effect = buildEffect(event, intensity) ?: return false
        executor.execute {
            try {
                vibrator.vibrate(effect)
            } catch (e: SecurityException) {
                Log.w(TAG, "VIBRATE permission denied for event=$event", e)
            } catch (e: Exception) {
                Log.w(TAG, "Haptic trigger failed for event=$event", e)
            }
        }
        return true
    }

    private fun buildEffect(event: String, intensity: Float): VibrationEffect? {
        val hasAmp = cachedHasAmplitudeControl

        fun amp(minAmp: Int, maxAmp: Int): Int {
            if (!hasAmp) return VibrationEffect.DEFAULT_AMPLITUDE
            return (minAmp + (maxAmp - minAmp) * intensity).roundToInt().coerceIn(80, 255)
        }

        return when (event) {
            "tick" -> VibrationEffect.createOneShot(
                (18L + (10L * intensity).roundToInt()),
                amp(155, 225)
            )
            "tap" -> VibrationEffect.createOneShot(
                28L,
                amp(205, 255)
            )
            "thud" -> VibrationEffect.createOneShot(
                52L,
                amp(230, 255)
            )
            "confirm" -> VibrationEffect.createWaveform(
                longArrayOf(0L, 26L, 65L, 45L),
                intArrayOf(0, amp(185, 220), 0, 255),
                -1
            )
            "error" -> VibrationEffect.createWaveform(
                longArrayOf(0L, 34L, 55L, 34L, 55L, 52L),
                intArrayOf(0, 240, 0, 240, 0, 255),
                -1
            )
            else -> null
        }
    }

    private fun playMicroSound(event: String, volume: Float) {
        val executor = audioExecutor ?: return
        if (executor.isShutdown) return

        val cacheKey = if (event == "tick") {
            val bucket = (volume * 3f).roundToInt().coerceIn(0, 3)
            "tick_$bucket"
        } else {
            event
        }

        executor.execute {
            var track: AudioTrack? = null
            try {
                val samples = pcmCache.computeIfAbsent(cacheKey) { synthesize(event, volume) }
                if (samples.isEmpty()) return@execute

                // Bound concurrent AudioTracks to prevent mixer exhaustion on rapid taps.
                if (activeTracks.size >= MAX_CONCURRENT_TRACKS) {
                    val oldest = activeTracks.firstOrNull()
                    if (oldest != null && activeTracks.remove(oldest)) {
                        safeReleaseTrack(oldest)
                    }
                }

                val bufferBytes = samples.size * 2
                val created = AudioTrack.Builder()
                    .setAudioAttributes(audioAttributes)
                    .setAudioFormat(audioFormat)
                    .setBufferSizeInBytes(bufferBytes)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()

                if (created.state != AudioTrack.STATE_INITIALIZED) {
                    safeReleaseTrack(created)
                    return@execute
                }

                track = created
                val written = created.write(samples, 0, samples.size)
                if (written <= 0) {
                    safeReleaseTrack(created)
                    return@execute
                }

                val gain = (0.25f + 0.75f * volume).coerceIn(0.1f, 1.0f)
                created.setVolume(gain)
                activeTracks.add(created)
                created.play()

                // Schedule non-blocking cleanup after playback completes.
                val durationMs = ((samples.size * 1000L) / SAMPLE_RATE) + 30L
                val cleanupExecutor = audioExecutor
                if (cleanupExecutor != null && !cleanupExecutor.isShutdown) {
                    cleanupExecutor.schedule({
                        if (activeTracks.remove(created)) {
                            safeReleaseTrack(created)
                        }
                    }, durationMs, TimeUnit.MILLISECONDS)
                } else {
                    if (activeTracks.remove(created)) {
                        safeReleaseTrack(created)
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Micro-audio playback failed for event=$event", e)
                if (track != null) {
                    activeTracks.remove(track)
                    safeReleaseTrack(track)
                }
            }
        }
    }

    private fun safeReleaseTrack(track: AudioTrack) {
        try {
            if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
                track.stop()
            }
        } catch (_: IllegalStateException) {
            // Track already stopped or uninitialized.
        }
        try {
            track.release()
        } catch (_: Exception) {
            // Ignore double-release races during engine detach.
        }
    }

    private fun synthesize(event: String, intensity: Float): ShortArray {
        return when (event) {
            "tick" -> {
                val baseFreq = 1350.0 + 750.0 * intensity.toDouble()
                renderBurst(durationMs = 14, startFreq = baseFreq, endFreq = baseFreq * 0.55, decayMs = 2.6, gain = 0.52)
            }
            "tap" -> renderBurst(
                durationMs = 18,
                startFreq = 1050.0,
                endFreq = 420.0,
                decayMs = 3.8,
                gain = 0.58
            )
            "thud" -> renderBurst(
                durationMs = 38,
                startFreq = 250.0,
                endFreq = 95.0,
                decayMs = 9.5,
                gain = 0.65
            )
            "confirm" -> {
                val first = renderTone(durationMs = 34, freq = 880.0, decayMs = 11.0, gain = 0.42)
                val gap = ShortArray((SAMPLE_RATE * 0.042).roundToInt())
                val second = renderTone(durationMs = 75, freq = 1318.5, decayMs = 24.0, gain = 0.52)
                first + gap + second
            }
            "error" -> {
                val first = renderBurst(durationMs = 32, startFreq = 310.0, endFreq = 220.0, decayMs = 9.0, gain = 0.58)
                val gap = ShortArray((SAMPLE_RATE * 0.048).roundToInt())
                val second = renderBurst(durationMs = 44, startFreq = 230.0, endFreq = 150.0, decayMs = 12.0, gain = 0.65)
                first + gap + second
            }
            else -> ShortArray(0)
        }
    }

    private fun renderBurst(
        durationMs: Int,
        startFreq: Double,
        endFreq: Double,
        decayMs: Double,
        gain: Double
    ): ShortArray {
        val count = (SAMPLE_RATE * durationMs) / 1000
        val out = ShortArray(count)
        var phase = 0.0
        for (i in 0 until count) {
            val tMs = (i * 1000.0) / SAMPLE_RATE
            val progress = i.toDouble() / count.coerceAtLeast(1)
            val freq = startFreq + (endFreq - startFreq) * progress
            phase += 2.0 * PI * freq / SAMPLE_RATE
            val attack = (tMs / 0.8).coerceAtMost(1.0)
            val env = attack * exp(-tMs / decayMs)
            val sample = (sin(phase) * env * gain * Short.MAX_VALUE).roundToInt()
            out[i] = sample.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
        }
        return out
    }

    private fun renderTone(
        durationMs: Int,
        freq: Double,
        decayMs: Double,
        gain: Double
    ): ShortArray {
        val count = (SAMPLE_RATE * durationMs) / 1000
        val out = ShortArray(count)
        for (i in 0 until count) {
            val tSec = i.toDouble() / SAMPLE_RATE
            val tMs = tSec * 1000.0
            val attack = (tMs / 2.0).coerceAtMost(1.0)
            val env = attack * exp(-tMs / decayMs)
            val wave = 0.78 * sin(2.0 * PI * freq * tSec) +
                0.22 * sin(2.0 * PI * (freq * 2.0) * tSec)
            val sample = (wave * env * gain * Short.MAX_VALUE).roundToInt()
            out[i] = sample.coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
        }
        return out
    }

    companion object {
        private const val TAG = "TactileKitPlugin"
        private const val SAMPLE_RATE = 44100
        private const val MAX_CONCURRENT_TRACKS = 3
    }
}
