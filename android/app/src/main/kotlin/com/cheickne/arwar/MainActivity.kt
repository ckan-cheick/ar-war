package com.cheickne.arwar

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.net.wifi.WifiManager
import android.os.Build
import android.os.PowerManager
import android.view.Surface
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMethodCodec
import kotlin.math.abs
import kotlin.math.sqrt

/** Pont natif minimal : orientation du téléphone, écran allumé, chaleur et découverte Wi-Fi. */
class MainActivity : FlutterActivity(), EventChannel.StreamHandler, SensorEventListener {
    private var sink: EventChannel.EventSink? = null
    private var multicast: WifiManager.MulticastLock? = null
    private var orientationSensor: Sensor? = null
    private val quaternion = FloatArray(4)
    private var movement = 0f
    private var listening = false
    private var frames: FrameTap? = null
    private var sounds: Sounds? = null

    private val sensors by lazy { getSystemService(Context.SENSOR_SERVICE) as SensorManager }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        EventChannel(messenger, "ar_war/motion").setStreamHandler(this)
        val tap = FrameTap(this).also { frames = it }
        EventChannel(messenger, "ar_war/frames").setStreamHandler(tap)
        val player = Sounds(applicationContext).also { sounds = it }
        MethodChannel(messenger, "ar_war/sounds", StandardMethodCodec.INSTANCE, messenger.makeBackgroundTaskQueue()).setMethodCallHandler(player)
        MethodChannel(messenger, "ar_war/device").setMethodCallHandler { call, result ->
            when (call.method) {
                "keepAwake" -> {
                    val flag = WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                    if (call.arguments == true) window.addFlags(flag) else window.clearFlags(flag)
                    // La caméra filme à 30 images/s : 60 Hz suffisent en partie et évitent la surchauffe.
                    window.attributes = window.attributes.apply { preferredRefreshRate = if (call.arguments == true) 60f else 0f }
                    result.success(null)
                }
                "multicast" -> {
                    multicast(call.arguments == true)
                    result.success(null)
                }
                "pace" -> {
                    tap.every = (call.arguments as Int).toLong()
                    result.success(null)
                }
                "closer" -> {
                    tap.closer = call.arguments as Boolean
                    result.success(null)
                }
                "heat" -> result.success(heat())
                "rotation" -> result.success(displayRotation())
                "gyroscope" -> result.success(sensors.getDefaultSensor(Sensor.TYPE_GYROSCOPE) != null)
                else -> result.notImplemented()
            }
        }
    }

    // --- Orientation -------------------------------------------------------

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        sink = events
        // Gyroscope fusionné sans boussole en priorité ; repli pour les téléphones sans gyroscope.
        orientationSensor = sensors.getDefaultSensor(Sensor.TYPE_GAME_ROTATION_VECTOR)
            ?: sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
            ?: sensors.getDefaultSensor(Sensor.TYPE_GEOMAGNETIC_ROTATION_VECTOR)
        if (orientationSensor == null) {
            events?.error("no_sensor", "Aucun capteur d'orientation", null)
            return
        }
        listening = true
        register()
    }

    override fun onCancel(arguments: Any?) {
        listening = false
        sensors.unregisterListener(this)
        sink = null
    }

    private fun register() {
        orientationSensor?.let { sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME) }
        // Agitation : l'accéléromètre brut suffit quand le téléphone ne calcule pas l'accélération sans gravité.
        (sensors.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION) ?: sensors.getDefaultSensor(Sensor.TYPE_ACCELEROMETER))?.let { sensors.registerListener(this, it, SensorManager.SENSOR_DELAY_GAME) }
    }

    override fun onResume() {
        super.onResume()
        if (listening) register()
        sounds?.resume()
    }

    override fun onPause() {
        sounds?.pause()
        sensors.unregisterListener(this)
        super.onPause()
    }

    override fun onSensorChanged(event: SensorEvent) {
        val v = event.values
        if (event.sensor.type == Sensor.TYPE_LINEAR_ACCELERATION) {
            val a = sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
            movement += (a - movement) * 0.08f
            return
        }
        if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) {
            val a = abs(sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]) - SensorManager.GRAVITY_EARTH)
            movement += (a - movement) * 0.08f
            return
        }
        // Android renvoie (w, x, y, z).
        SensorManager.getQuaternionFromVector(quaternion, v)
        sink?.success(
            doubleArrayOf(
                quaternion[1].toDouble(), quaternion[2].toDouble(), quaternion[3].toDouble(), quaternion[0].toDouble(),
                movement.toDouble(), displayRotation().toDouble(),
            )
        )
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    @Suppress("DEPRECATION")
    private fun displayRotation(): Int {
        val d = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) display else windowManager.defaultDisplay
        return when (d?.rotation) {
            Surface.ROTATION_90 -> 90
            Surface.ROTATION_180 -> 180
            Surface.ROTATION_270 -> 270
            else -> 0
        }
    }

    /** Échauffement vu par Android : 0 normal, 1 léger, 2 modéré (il commence à ralentir le téléphone), 3 et plus : fort. */
    private fun heat(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) (getSystemService(Context.POWER_SERVICE) as PowerManager).currentThermalStatus else 0

    // --- Réseau local ------------------------------------------------------

    /** Sans ce verrou, beaucoup de téléphones filtrent les annonces de parties sur le Wi-Fi. */
    private fun multicast(enabled: Boolean) {
        try {
            if (enabled && multicast == null) {
                val wifi = applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
                multicast = wifi.createMulticastLock("ar_war").apply { setReferenceCounted(false); acquire() }
            } else if (!enabled) {
                multicast?.release()
                multicast = null
            }
        } catch (_: Exception) {
            multicast = null
        }
    }

    override fun onDestroy() {
        multicast(false)
        frames?.stop()
        sounds?.release()
        super.onDestroy()
    }
}
