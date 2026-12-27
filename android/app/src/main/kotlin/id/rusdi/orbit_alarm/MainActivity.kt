package id.rusdi.orbit_alarm

import android.Manifest
import android.app.Activity
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.RingtoneManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.OpenableColumns
import android.view.WindowManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import kotlin.math.PI
import kotlin.math.sin
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    companion object {
        private const val NATIVE_CHANNEL = "id.rusdi.orbit_alarm/native"
        private const val SHAKE_CHANNEL = "id.rusdi.orbit_alarm/shake"
        private const val PICK_AUDIO_REQUEST = 49102
        private const val AUDIO_PERM_REQUEST = 49103
    }

    private var pendingAudioPickResult: MethodChannel.Result? = null
    private var mediaPlayer: MediaPlayer? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private var previewStopRunnable: Runnable? = null

    private var sensorManager: SensorManager? = null
    private var shakeListener: SensorEventListener? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, NATIVE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pickAudioFile" -> startAudioPicker(result)
                    "previewSound" -> {
                        val source = call.argument<String>("source") ?: "Default"
                        playSoundInternal(source, looping = false, autoStopMs = 4200L)
                        result.success(true)
                    }
                    "playAlarm" -> {
                        val source = call.argument<String>("source") ?: "Default"
                        playSoundInternal(source, looping = true, autoStopMs = null)
                        result.success(true)
                    }
                    "stopSound" -> {
                        stopActiveSound()
                        result.success(true)
                    }
                    "openUrl" -> {
                        val url = call.argument<String>("url")
                        result.success(openExternalUrl(url))
                    }
                    "setLockscreenFlags" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        applyLockscreenFlags(enabled)
                        result.success(true)
                    }
                    "requestStartupPermissions" -> {
                        requestAudioStoragePermission()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SHAKE_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events == null) return
                    registerShakeDetector(events)
                }

                override fun onCancel(arguments: Any?) {
                    unregisterShakeDetector()
                }
            })
    }

    private fun startAudioPicker(result: MethodChannel.Result) {
        if (pendingAudioPickResult != null) {
            result.error("BUSY", "Pemilih suara sedang terbuka.", null)
            return
        }
        pendingAudioPickResult = result
        try {
            val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "audio/*"
                addFlags(
                    Intent.FLAG_GRANT_READ_URI_PERMISSION or
                        Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                )
            }
            @Suppress("DEPRECATION")
            startActivityForResult(intent, PICK_AUDIO_REQUEST)
        } catch (e: Exception) {
            pendingAudioPickResult = null
            result.error("PICKER_ERROR", e.message, null)
        }
    }

    @Deprecated("Required for ActivityResult compatibility across FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == PICK_AUDIO_REQUEST) {
            val callback = pendingAudioPickResult
            pendingAudioPickResult = null
            if (callback == null) return
            if (resultCode != Activity.RESULT_OK || data?.data == null) {
                callback.success(null)
                return
            }
            val uri = data.data!!
            try {
                contentResolver.takePersistableUriPermission(
                    uri,
                    Intent.FLAG_GRANT_READ_URI_PERMISSION
                )
            } catch (_: Exception) {
                // Some document providers issue temporary grants only.
            }
            val name = queryDisplayName(uri)
            callback.success(mapOf("uri" to uri.toString(), "name" to name))
            return
        }
        super.onActivityResult(requestCode, resultCode, data)
    }

    private fun queryDisplayName(uri: Uri): String {
        try {
            contentResolver.query(uri, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)
                ?.use { cursor ->
                    if (cursor.moveToFirst()) {
                        val idx = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
                        if (idx >= 0) {
                            val raw = cursor.getString(idx)
                            if (!raw.isNullOrBlank()) {
                                return raw.substringBeforeLast('.')
                            }
                        }
                    }
                }
        } catch (_: Exception) {}
        return uri.lastPathSegment?.substringAfterLast('/')?.substringBeforeLast('.') ?: "Audio"
    }

    private fun requestAudioStoragePermission() {
        val perm = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            Manifest.permission.READ_MEDIA_AUDIO
        } else {
            Manifest.permission.READ_EXTERNAL_STORAGE
        }
        if (ContextCompat.checkSelfPermission(this, perm) != PackageManager.PERMISSION_GRANTED) {
            ActivityCompat.requestPermissions(this, arrayOf(perm), AUDIO_PERM_REQUEST)
        }
    }

    private fun playSoundInternal(source: String, looping: Boolean, autoStopMs: Long?) {
        stopActiveSound()
        if (looping) {
            try {
                val audioManager = getSystemService(Context.AUDIO_SERVICE) as? AudioManager
                if (audioManager != null) {
                    val maxVol = audioManager.getStreamMaxVolume(AudioManager.STREAM_ALARM)
                    val curVol = audioManager.getStreamVolume(AudioManager.STREAM_ALARM)
                    val target = ((maxVol * 3) / 4).coerceAtLeast(1)
                    if (curVol < target) {
                        audioManager.setStreamVolume(AudioManager.STREAM_ALARM, target, 0)
                    }
                }
            } catch (_: Exception) {}
        }
        try {
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ALARM)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            when {
                source.startsWith("content://") || source.startsWith("file://") -> {
                    player.setDataSource(applicationContext, Uri.parse(source))
                }
                source == "Planet" || source == "Bintang" || source == "Kapsul" -> {
                    val toneFile = ensurePresetTone(source)
                    player.setDataSource(toneFile.absolutePath)
                }
                else -> {
                    val alarmUri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_NOTIFICATION)
                        ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                    if (alarmUri != null) {
                        player.setDataSource(applicationContext, alarmUri)
                    } else {
                        val fallback = ensurePresetTone("Planet")
                        player.setDataSource(fallback.absolutePath)
                    }
                }
            }
            player.isLooping = looping
            player.prepare()
            player.start()
            mediaPlayer = player
            if (!looping && autoStopMs != null) {
                val stopTask = Runnable { stopActiveSound() }
                previewStopRunnable = stopTask
                mainHandler.postDelayed(stopTask, autoStopMs)
            }
        } catch (_: Exception) {
            // Fallback to generated preset if user URI became unavailable.
            try {
                val fallback = ensurePresetTone("Planet")
                val player = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_ALARM)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    setDataSource(fallback.absolutePath)
                    isLooping = looping
                    prepare()
                    start()
                }
                mediaPlayer = player
            } catch (_: Exception) {}
        }
    }

    private fun stopActiveSound() {
        previewStopRunnable?.let { mainHandler.removeCallbacks(it) }
        previewStopRunnable = null
        mediaPlayer?.let { player ->
            try {
                if (player.isPlaying) player.stop()
            } catch (_: Exception) {}
            try {
                player.release()
            } catch (_: Exception) {}
        }
        mediaPlayer = null
    }

    private fun ensurePresetTone(preset: String): File {
        val dir = File(filesDir, "orbit_tones").apply { mkdirs() }
        val file = File(dir, "${preset.lowercase()}.wav")
        if (file.exists() && file.length() > 44) return file
        val freqs = when (preset) {
            "Planet" -> doubleArrayOf(523.25, 659.25, 783.99)
            "Bintang" -> doubleArrayOf(659.25, 880.00, 1046.50)
            "Kapsul" -> doubleArrayOf(440.00, 554.37, 659.25, 880.00)
            else -> doubleArrayOf(587.33, 739.99, 880.00)
        }
        writeWavChime(file, freqs)
        return file
    }

    private fun writeWavChime(file: File, freqs: DoubleArray) {
        val sampleRate = 22050
        val noteSamples = (sampleRate * 0.24).toInt()
        val gapSamples = (sampleRate * 0.05).toInt()
        val totalSamples = freqs.size * (noteSamples + gapSamples)
        val dataSize = totalSamples * 2
        val pcm = ByteArray(44 + dataSize)

        fun putIntLE(offset: Int, value: Int) {
            pcm[offset] = (value and 0xFF).toByte()
            pcm[offset + 1] = ((value shr 8) and 0xFF).toByte()
            pcm[offset + 2] = ((value shr 16) and 0xFF).toByte()
            pcm[offset + 3] = ((value shr 24) and 0xFF).toByte()
        }

        fun putShortLE(offset: Int, value: Int) {
            pcm[offset] = (value and 0xFF).toByte()
            pcm[offset + 1] = ((value shr 8) and 0xFF).toByte()
        }

        "RIFF".toByteArray().copyInto(pcm, 0)
        putIntLE(4, 36 + dataSize)
        "WAVEfmt ".toByteArray().copyInto(pcm, 8)
        putIntLE(16, 16)
        putShortLE(20, 1)
        putShortLE(22, 1)
        putIntLE(24, sampleRate)
        putIntLE(28, sampleRate * 2)
        putShortLE(32, 2)
        putShortLE(34, 16)
        "data".toByteArray().copyInto(pcm, 36)
        putIntLE(40, dataSize)

        var idx = 0
        for (freq in freqs) {
            for (n in 0 until noteSamples) {
                val t = n.toDouble() / sampleRate
                val env = (1.0 - n.toDouble() / noteSamples) *
                    (if (n < 300) n / 300.0 else 1.0)
                val wave = (sin(2.0 * PI * freq * t) * 0.7 +
                    sin(2.0 * PI * freq * 2.0 * t) * 0.25) * env
                val sample = (wave * 24000.0).toInt().coerceIn(-32768, 32767)
                putShortLE(44 + idx * 2, sample)
                idx++
            }
            idx += gapSamples
        }

        FileOutputStream(file).use { it.write(pcm) }
    }

    private fun openExternalUrl(url: String?): Boolean {
        if (url.isNullOrBlank()) return false
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun applyLockscreenFlags(enabled: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(enabled)
            setTurnScreenOn(enabled)
        }
        if (enabled) {
            window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        }
    }

    private fun registerShakeDetector(events: EventChannel.EventSink) {
        unregisterShakeDetector()
        val manager = getSystemService(Context.SENSOR_SERVICE) as? SensorManager ?: return
        val accel = manager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) ?: return
        val gravity = FloatArray(3)
        var initialized = false
        var lastEmitMs = 0L
        val listener = object : SensorEventListener {
            override fun onSensorChanged(event: SensorEvent) {
                val alpha = 0.8f
                if (!initialized) {
                    gravity[0] = event.values[0]
                    gravity[1] = event.values[1]
                    gravity[2] = event.values[2]
                    initialized = true
                    return
                }
                gravity[0] = alpha * gravity[0] + (1 - alpha) * event.values[0]
                gravity[1] = alpha * gravity[1] + (1 - alpha) * event.values[1]
                gravity[2] = alpha * gravity[2] + (1 - alpha) * event.values[2]

                val lx = event.values[0] - gravity[0]
                val ly = event.values[1] - gravity[1]
                val lz = event.values[2] - gravity[2]
                val mag = sqrt((lx * lx + ly * ly + lz * lz).toDouble())
                val nowMs = System.currentTimeMillis()
                if (mag > 2.2 && nowMs - lastEmitMs > 45L) {
                    lastEmitMs = nowMs
                    mainHandler.post {
                        events.success(
                            mapOf(
                                "ax" to lx.toDouble(),
                                "ay" to ly.toDouble(),
                                "az" to lz.toDouble()
                            )
                        )
                    }
                }
            }

            override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
        }
        if (manager.registerListener(listener, accel, SensorManager.SENSOR_DELAY_GAME)) {
            sensorManager = manager
            shakeListener = listener
        }
    }

    private fun unregisterShakeDetector() {
        shakeListener?.let { listener ->
            sensorManager?.unregisterListener(listener)
        }
        shakeListener = null
        sensorManager = null
    }

    override fun onDestroy() {
        stopActiveSound()
        unregisterShakeDetector()
        super.onDestroy()
    }
}
