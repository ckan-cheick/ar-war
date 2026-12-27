package com.cheickne.arwar

import android.content.Context
import android.media.AudioAttributes
import android.media.SoundPool
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * Sons courts et vibrations du jeu : UN seul message par son, traité hors du fil d'affichage.
 *
 * Le module audio de Flutter en demande quatre, puis interroge chaque lecteur à chaque image.
 */
class Sounds(private val context: Context) : MethodChannel.MethodCallHandler {
    private var pool: SoundPool? = null
    private var ids = IntArray(0)
    private var loop = 0

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "play" -> {
                val a = call.arguments as DoubleArray
                val id = ids.getOrElse(a[0].toInt()) { 0 }
                if (id != 0) pool?.play(id, a[1].toFloat(), a[2].toFloat(), 1, 0, 1f)
            }
            "loop" -> {
                val a = call.arguments as DoubleArray
                loop(ids.getOrElse(a[0].toInt()) { 0 }, a[1].toFloat(), a[2].toFloat())
            }
            "vibrate" -> vibrate(call.argument<Int>("ms") ?: 20, call.argument<Int>("amplitude") ?: 120)
            "load" -> load(call.arguments as List<*>)
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun load(paths: List<*>) {
        if (pool != null) return
        val p = SoundPool.Builder()
            .setMaxStreams(14)
            .setAudioAttributes(
                AudioAttributes.Builder().setUsage(AudioAttributes.USAGE_GAME).setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION).build()
            )
            .build()
        val flutter = FlutterInjector.instance().flutterLoader()
        ids = IntArray(paths.size) { i ->
            try {
                context.assets.openFd(flutter.getLookupKeyForAsset(paths[i] as String)).use { p.load(it, 1) }
            } catch (e: Exception) {
                Log.w("AR_WAR", "Son illisible : ${paths[i]} $e")
                0
            }
        }
        pool = p
    }

    /** Son continu : démarre au premier appel, puis suit le volume. Volume nul : il s'arrête. */
    private fun loop(id: Int, left: Float, right: Float) {
        val p = pool ?: return
        if (left + right <= 0f) {
            if (loop != 0) p.stop(loop)
            loop = 0
        } else if (loop == 0) {
            if (id != 0) loop = p.play(id, left, right, 2, -1, 1f)
        } else {
            p.setVolume(loop, left, right)
        }
    }

    fun pause() = pool?.autoPause()

    fun resume() = pool?.autoResume()

    fun release() {
        pool?.release()
        pool = null
    }

    @Suppress("DEPRECATION")
    private fun vibrate(ms: Int, amplitude: Int) {
        val vibrator = context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator ?: return
        if (!vibrator.hasVibrator()) return
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                vibrator.vibrate(VibrationEffect.createOneShot(ms.toLong().coerceIn(1, 1000), amplitude.coerceIn(1, 255)))
            } else {
                vibrator.vibrate(ms.toLong())
            }
        } catch (_: Exception) {
            // Une vibration refusée par le système ne doit jamais interrompre la partie.
        }
    }
}
