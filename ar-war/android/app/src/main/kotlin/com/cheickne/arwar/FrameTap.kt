package com.cheickne.arwar

import android.os.Handler
import android.os.Looper
import android.os.Process
import android.os.SystemClock
import android.util.Log
import android.util.Size
import androidx.camera.core.AspectRatio
import androidx.camera.core.CameraSelector
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import androidx.camera.core.resolutionselector.AspectRatioStrategy
import androidx.camera.core.resolutionselector.ResolutionSelector
import androidx.camera.core.resolutionselector.ResolutionStrategy
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.EventChannel
import java.nio.ByteBuffer
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

/**
 * Lit les images de la caméra à côté du module Flutter, sur un fil prioritaire.
 *
 * Chaque image est réduite ici et seule la miniature part vers le jeu : le suivi du décor reste en phase avec l'image
 * affichée. L'image complète (détection de personne, couleurs) n'est envoyée que de temps en temps.
 */
class FrameTap(private val activity: FlutterActivity) : EventChannel.StreamHandler {
    private val main = Handler(Looper.getMainLooper())
    private var sink: EventChannel.EventSink? = null
    private var analysis: ImageAnalysis? = null
    private var provider: ProcessCameraProvider? = null
    private var executor: ExecutorService? = null

    private var luma = ByteArray(0)
    private var row = ByteArray(0)
    private var row2 = ByteArray(0)
    private var lastFull = 0L

    /** Mémoires réutilisées à tour de rôle : en créer à chaque image ferait travailler le ramasse-miettes sans arrêt. */
    private val smalls = arrayOfNulls<FloatArray>(4)
    private val fulls = arrayOfNulls<ByteArray>(3)
    private var turn = 0
    private var fullTurn = 0

    /** Temps minimal entre deux images complètes (ms). */
    @Volatile var every = 250L

    /** Recherche de personnes : images en 1280 x 720, envoyées en 640 x 360 (vue entière, ou centre en détail). */
    private var people = false

    /** N'envoyer que le centre de l'image, deux fois plus détaillé : une personne éloignée y est reconnaissable. */
    @Volatile var closer = false

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val args = arguments as? Map<*, *> ?: emptyMap<Any, Any>()
        val rotation = args["rotation"] as? Int ?: 0
        every = (args["fullEvery"] as? Int ?: 250).toLong()
        people = args["people"] as? Boolean ?: false
        closer = false
        stop()
        sink = events
        val future = ProcessCameraProvider.getInstance(activity)
        future.addListener({
            if (sink !== events) return@addListener
            try {
                val p = future.get()
                val worker = Executors.newSingleThreadExecutor { r ->
                    Thread({
                        Process.setThreadPriority(Process.THREAD_PRIORITY_DISPLAY)
                        r.run()
                    }, "ar_war_images")
                }
                val a = ImageAnalysis.Builder()
                    .setResolutionSelector(
                        ResolutionSelector.Builder()
                            .setAspectRatioStrategy(AspectRatioStrategy(AspectRatio.RATIO_16_9, AspectRatioStrategy.FALLBACK_RULE_AUTO))
                            .setResolutionStrategy(ResolutionStrategy(if (people) Size(1280, 720) else Size(640, 360), ResolutionStrategy.FALLBACK_RULE_CLOSEST_HIGHER_THEN_LOWER))
                            .build()
                    )
                    .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                    .build()
                a.setAnalyzer(worker) { image ->
                    try {
                        read(image, rotation, events)
                    } catch (e: Exception) {
                        Log.w("AR_WAR", "Image illisible : $e")
                    } finally {
                        image.close()
                    }
                }
                p.bindToLifecycle(activity as LifecycleOwner, CameraSelector.DEFAULT_BACK_CAMERA, a)
                provider = p
                analysis = a
                executor = worker
            } catch (e: Exception) {
                events.error("bind", e.toString(), null)
            }
        }, ContextCompat.getMainExecutor(activity))
    }

    override fun onCancel(arguments: Any?) = stop()

    fun stop() {
        sink = null
        analysis?.let {
            it.clearAnalyzer()
            try {
                provider?.unbind(it)
            } catch (_: Exception) {
                // La caméra est déjà fermée.
            }
        }
        analysis = null
        executor?.shutdown()
        executor = null
    }

    private fun read(image: ImageProxy, rotation: Int, events: EventChannel.EventSink) {
        val start = System.nanoTime() / 1000
        val due = SystemClock.elapsedRealtime() - lastFull >= every
        val w = image.width
        val h = image.height
        val y = image.planes[0]
        if (luma.size != w * h) luma = ByteArray(w * h)
        copy(y.buffer, y.rowStride, w, h)

        val sideways = rotation % 180 != 0
        val rw = if (sideways) h else w
        val rh = if (sideways) w else h
        val sw = SMALL
        val sh = (sw * rh / rw) and 3.inv()
        val small = reduce(w, h, rotation, rw, rh, sw, sh)
        main.post { if (sink === events) events.success(listOf("small", small, sw, sh, start)) }
        if (!due) return

        lastFull = SystemClock.elapsedRealtime()
        val ratio = maxOf(1, if (people) w / 640 else w / 160)
        val fw = w / ratio and 3.inv()
        val fh = h / ratio and 3.inv()
        val near = people && closer && ratio > 1
        val full = nv21(image, w, h, fw, fh, if (near) 1 else ratio)
        main.post { if (sink === events) events.success(listOf("full", full, fw, fh, if (near) ratio else 1, start)) }
    }

    private fun copy(b: ByteBuffer, stride: Int, w: Int, h: Int) {
        b.rewind()
        if (stride == w) {
            b.get(luma, 0, w * h)
            return
        }
        for (j in 0 until h) {
            b.position(j * stride)
            b.get(luma, j * w, w)
        }
    }

    /** Même calcul que VisualGyro.reduce (Dart) : redresse, recadre au centre et moyenne 16 points par case. */
    private fun reduce(w: Int, h: Int, rotation: Int, rw: Int, rh: Int, sw: Int, sh: Int): FloatArray {
        val origin: Int
        val dx: Int
        val dy: Int
        when (rotation) {
            90 -> { origin = (h - 1) * w; dx = -w; dy = 1 }
            180 -> { origin = h * w - 1; dx = -1; dy = -w }
            270 -> { origin = w - 1; dx = w; dy = -1 }
            else -> { origin = 0; dx = 1; dy = w }
        }
        val c = rw.toDouble() / sw
        val top = (rh - sh * c) / 2
        val ix = IntArray(sw * 4) { ((it + .5) * c / 4).toInt() * dx }
        val iy = IntArray(sh * 4) { origin + (top + (it + .5) * c / 4).toInt() * dy }
        turn++
        val out = smalls[turn % smalls.size]?.takeIf { it.size == sw * sh } ?: FloatArray(sw * sh).also { smalls[turn % smalls.size] = it }
        val b = luma
        var k = 0
        for (j in 0 until sh) {
            for (i in 0 until sw) {
                var s = 0
                for (m in j * 4 until j * 4 + 4) {
                    val r = iy[m]
                    for (n in i * 4 until i * 4 + 4) s += b[r + ix[n]].toInt() and 255
                }
                out[k++] = s / 16f
            }
        }
        return out
    }

    /** Partie centrale de [fw] x [fh] points, un point gardé sur [step]. */
    private fun nv21(image: ImageProxy, w: Int, h: Int, fw: Int, fh: Int, step: Int): ByteArray {
        val x0 = (w - fw * step) / 2 and 1.inv()
        val y0 = (h - fh * step) / 2 and 1.inv()
        val size = fw * fh * 3 / 2
        val n = fullTurn++ % fulls.size
        val out = fulls[n]?.takeIf { it.size == size } ?: ByteArray(size).also { fulls[n] = it }
        var k = 0
        for (j in 0 until fh) {
            val at = (y0 + j * step) * w + x0
            if (step == 1) {
                System.arraycopy(luma, at, out, k, fw)
                k += fw
            } else {
                for (i in 0 until fw) out[k++] = luma[at + i * step]
            }
        }
        val u = image.planes[1]
        val v = image.planes[2]
        if (row.size < u.rowStride) row = ByteArray(u.rowStride)
        if (row2.size < v.rowStride) row2 = ByteArray(v.rowStride)
        for (j in 0 until fh / 2) {
            line(u.buffer, (y0 / 2 + j * step) * u.rowStride, row)
            line(v.buffer, (y0 / 2 + j * step) * v.rowStride, row2)
            for (i in 0 until fw / 2) {
                out[k++] = row2[(x0 / 2 + i * step) * v.pixelStride]
                out[k++] = row[(x0 / 2 + i * step) * u.pixelStride]
            }
        }
        return out
    }

    private fun line(b: ByteBuffer, at: Int, into: ByteArray) {
        b.position(at)
        b.get(into, 0, minOf(into.size, b.remaining()))
    }

    private companion object {
        const val SMALL = 160
    }
}
