package app.moment.moment_timer

import android.app.Activity
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.Ringtone
import android.media.RingtoneManager
import android.media.SoundPool
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val handler = Handler(Looper.getMainLooper())
    private var pickerResult: MethodChannel.Result? = null
    private var ringtone: Ringtone? = null
    private var preparedUri: String? = null
    private val stopRingtone = Runnable { ringtone?.stop() }
    private val alarmAudioAttributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ALARM)
        .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
        .build()
    private var countdownPool: SoundPool? = null
    private var countdownSample = 0
    private var countdownStream = 0

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        volumeControlStream = AudioManager.STREAM_MUSIC
        prepareCountdownTick()
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.moment/alerts")
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "chooseSystemTone" -> {
                            if (pickerResult != null) {
                                result.error("picker_busy", "铃声选择器已打开", null)
                            } else {
                                val uri = call.argument<String>("uri")
                                    ?.let(Uri::parse) ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                                val intent = Intent(RingtoneManager.ACTION_RINGTONE_PICKER).apply {
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_TYPE, RingtoneManager.TYPE_ALARM)
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_TITLE, "计时结束铃声")
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_DEFAULT, true)
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_SHOW_SILENT, false)
                                    putExtra(RingtoneManager.EXTRA_RINGTONE_EXISTING_URI, uri)
                                    putExtra(
                                        RingtoneManager.EXTRA_RINGTONE_DEFAULT_URI,
                                        RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
                                    )
                                }
                                pickerResult = result
                                try {
                                    startActivityForResult(intent, 7051)
                                } catch (error: Exception) {
                                    pickerResult = null
                                    result.error("picker_unavailable", "当前系统没有铃声选择器", error.message)
                                }
                            }
                        }
                        "prepareSystemTone" -> {
                            prepareRingtone(call.argument<String>("uri"))
                            result.success(null)
                        }
                        "playSystemTone" -> {
                            prepareRingtone(call.argument<String>("uri"))
                            handler.removeCallbacks(stopRingtone)
                            ringtone?.play()
                            handler.postDelayed(stopRingtone, 6000)
                            result.success(null)
                        }
                        "playCountdownTick" -> {
                            val pool = countdownPool
                            if (pool == null || countdownSample == 0) {
                                result.success(false)
                            } else {
                                countdownStream = pool.play(countdownSample, 1f, 1f, 1, 0, 1f)
                                if (countdownStream == 0) Log.w("MomentAlerts", "Countdown sound did not start")
                                result.success(countdownStream != 0)
                            }
                        }
                        "vibrateFinish" -> {
                            val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                getSystemService(VibratorManager::class.java).defaultVibrator
                            } else {
                                @Suppress("DEPRECATION")
                                getSystemService(VIBRATOR_SERVICE) as Vibrator
                            }
                            val pattern = longArrayOf(0, 500, 180, 500, 180, 700)
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                                vibrator.vibrate(VibrationEffect.createWaveform(pattern, -1))
                            } else {
                                @Suppress("DEPRECATION")
                                vibrator.vibrate(pattern, -1)
                            }
                            result.success(null)
                        }
                        "stopAlerts" -> {
                            handler.removeCallbacks(stopRingtone)
                            ringtone?.stop()
                            if (countdownStream != 0) countdownPool?.stop(countdownStream)
                            countdownStream = 0
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                                getSystemService(VibratorManager::class.java).defaultVibrator.cancel()
                            } else {
                                @Suppress("DEPRECATION")
                                (getSystemService(VIBRATOR_SERVICE) as Vibrator).cancel()
                            }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (error: Exception) {
                    result.error("alert_error", "提醒操作失败", error.message)
                }
            }
    }

    private fun prepareCountdownTick() {
        try {
            val pool = SoundPool.Builder()
                .setMaxStreams(1)
                .setAudioAttributes(AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build())
                .build()
            countdownPool = pool
            pool.setOnLoadCompleteListener { loadedPool, sample, status ->
                if (loadedPool === countdownPool) {
                    if (status == 0) {
                        countdownSample = sample
                    } else {
                        Log.w("MomentAlerts", "Countdown sound failed to load: $status")
                    }
                }
            }
            val asset = FlutterInjector.instance().flutterLoader()
                .getLookupKeyForAsset("assets/audio/tick.wav")
            assets.openFd(asset).use { check(pool.load(it, 1) != 0) }
        } catch (error: Exception) {
            countdownPool?.release()
            countdownPool = null
            Log.w("MomentAlerts", "Countdown sound could not be preloaded", error)
        }
    }

    private fun prepareRingtone(uriString: String?) {
        val uri = uriString?.let(Uri::parse)
            ?: RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM)
        if (preparedUri == uri.toString() && ringtone != null) return
        ringtone?.stop()
        ringtone = RingtoneManager.getRingtone(this, uri)
            ?: RingtoneManager.getRingtone(this, RingtoneManager.getDefaultUri(RingtoneManager.TYPE_ALARM))
        ringtone?.audioAttributes = alarmAudioAttributes
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) ringtone?.isLooping = false
        preparedUri = uri.toString()
    }

    @Deprecated("Activity result is forwarded by FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != 7051) return
        val result = pickerResult ?: return
        pickerResult = null
        @Suppress("DEPRECATION")
        val uri = if (resultCode == Activity.RESULT_OK) {
            data?.getParcelableExtra<Uri>(RingtoneManager.EXTRA_RINGTONE_PICKED_URI)
        } else null
        if (uri == null) {
            result.success(null)
            return
        }
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: SecurityException) {
            // Built-in ringtone providers do not require a persistent grant.
        }
        val name = RingtoneManager.getRingtone(this, uri)?.getTitle(this) ?: "系统铃声"
        result.success(mapOf("uri" to uri.toString(), "name" to name))
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        ringtone?.stop()
        countdownPool?.release()
        countdownPool = null
        pickerResult?.success(null)
        pickerResult = null
        super.onDestroy()
    }
}
