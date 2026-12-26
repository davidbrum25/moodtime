package ar.brusan.moodtime

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Handler
import android.os.Looper
import kotlin.math.PI
import kotlin.math.atan2
import kotlin.math.cos
import kotlin.math.sin

/**
 * Hardware telemetry listener for Moodtime Sensor Lab & parallax atmosphere.
 * Emits throttled snapshots (~30 Hz) on the main thread and unregisters cleanly
 * when paused or cancelled to avoid background battery drain.
 */
class MoodtimeSensors(context: Context) : SensorEventListener {

    private val sensorManager: SensorManager? =
        context.getSystemService(Context.SENSOR_SERVICE) as? SensorManager
    private val mainHandler = Handler(Looper.getMainLooper())

    private val pressureSensor: Sensor? = sensorManager?.getDefaultSensor(Sensor.TYPE_PRESSURE)
    private val gravitySensor: Sensor? = sensorManager?.getDefaultSensor(Sensor.TYPE_GRAVITY)
    private val accelerometerSensor: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val magnetometerSensor: Sensor? =
        sensorManager?.getDefaultSensor(Sensor.TYPE_MAGNETIC_FIELD)
    private val gyroscopeSensor: Sensor? = sensorManager?.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
    private val lightSensor: Sensor? = sensorManager?.getDefaultSensor(Sensor.TYPE_LIGHT)

    private var onSnapshot: ((Map<String, Any?>) -> Unit)? = null
    private var isRegistered = false
    private var lastEmitMs = 0L

    private var pressureHpa: Double? = null
    private var headingDeg: Double? = null
    private var tiltX: Double = 0.0
    private var tiltY: Double = 0.0
    private var lux: Double? = null

    private val accelValues = FloatArray(3)
    private val magValues = FloatArray(3)
    private val rotationMatrix = FloatArray(9)
    private val orientationAngles = FloatArray(3)
    private var hasAccel = false
    private var hasMag = false

    private var sinSum: Double? = null
    private var cosSum: Double? = null

    fun capabilities(): Map<String, Boolean> {
        return mapOf(
            "hasBarometer" to (pressureSensor != null),
            "hasCompass" to (accelerometerSensor != null && magnetometerSensor != null),
            "hasGyroscope" to (gyroscopeSensor != null),
            "hasLight" to (lightSensor != null),
        )
    }

    fun start(listener: (Map<String, Any?>) -> Unit) {
        onSnapshot = listener
        if (isRegistered || sensorManager == null) return

        val delay = SensorManager.SENSOR_DELAY_UI
        pressureSensor?.let { sensorManager.registerListener(this, it, delay) }
        gravitySensor?.let { sensorManager.registerListener(this, it, delay) }
        accelerometerSensor?.let { sensorManager.registerListener(this, it, delay) }
        magnetometerSensor?.let { sensorManager.registerListener(this, it, delay) }
        lightSensor?.let { sensorManager.registerListener(this, it, delay) }
        isRegistered = true
        lastEmitMs = 0L
    }

    fun stop() {
        if (isRegistered) {
            sensorManager?.unregisterListener(this)
            isRegistered = false
        }
        mainHandler.removeCallbacksAndMessages(null)
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (event == null || !isRegistered) return

        when (event.sensor.type) {
            Sensor.TYPE_PRESSURE -> {
                val value = event.values[0].toDouble()
                if (value.isFinite() && value > 0.0) {
                    pressureHpa = value
                }
            }

            Sensor.TYPE_GRAVITY -> {
                applyTiltSample(event.values[0].toDouble(), event.values[1].toDouble())
            }

            Sensor.TYPE_ACCELEROMETER -> {
                System.arraycopy(event.values, 0, accelValues, 0, 3)
                hasAccel = true
                if (gravitySensor == null) {
                    applyTiltSample(event.values[0].toDouble(), event.values[1].toDouble())
                }
                updateAzimuth()
            }

            Sensor.TYPE_MAGNETIC_FIELD -> {
                System.arraycopy(event.values, 0, magValues, 0, 3)
                hasMag = true
                updateAzimuth()
            }

            Sensor.TYPE_LIGHT -> {
                val value = event.values[0].toDouble()
                if (value.isFinite() && value >= 0.0) {
                    lux = value
                }
            }
        }

        maybeEmit()
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {
        // No-op: Flutter receives continuous filtered readings.
    }

    private fun applyTiltSample(rawX: Double, rawY: Double) {
        val normX = (-rawX / SensorManager.GRAVITY_EARTH).coerceIn(-1.0, 1.0)
        val normY = (rawY / SensorManager.GRAVITY_EARTH).coerceIn(-1.0, 1.0)
        tiltX += TILT_ALPHA * (normX - tiltX)
        tiltY += TILT_ALPHA * (normY - tiltY)
    }

    private fun updateAzimuth() {
        if (!hasAccel || !hasMag) return
        val ok = SensorManager.getRotationMatrix(rotationMatrix, null, accelValues, magValues)
        if (!ok) return
        SensorManager.getOrientation(rotationMatrix, orientationAngles)
        val rawDeg = ((Math.toDegrees(orientationAngles[0].toDouble()) % 360.0) + 360.0) % 360.0
        val rad = rawDeg * PI / 180.0
        val s = sin(rad)
        val c = cos(rad)
        val prevSin = sinSum
        val prevCos = cosSum
        val smoothedSin = if (prevSin == null) s else prevSin + HEADING_ALPHA * (s - prevSin)
        val smoothedCos = if (prevCos == null) c else prevCos + HEADING_ALPHA * (c - prevCos)
        sinSum = smoothedSin
        cosSum = smoothedCos
        val deg = Math.toDegrees(atan2(smoothedSin, smoothedCos))
        headingDeg = ((deg % 360.0) + 360.0) % 360.0
    }

    private fun maybeEmit() {
        val callback = onSnapshot ?: return
        val now = System.currentTimeMillis()
        if (now - lastEmitMs < MIN_EMIT_INTERVAL_MS) return
        lastEmitMs = now

        val payload: Map<String, Any?> = mapOf(
            "pressureHpa" to pressureHpa,
            "headingDeg" to headingDeg,
            "tiltX" to tiltX,
            "tiltY" to tiltY,
            "lux" to lux,
            "timestamp" to now,
        )
        if (Looper.myLooper() == Looper.getMainLooper()) {
            callback(payload)
        } else {
            mainHandler.post { callback(payload) }
        }
    }

    companion object {
        private const val MIN_EMIT_INTERVAL_MS = 33L
        private const val TILT_ALPHA = 0.18
        private const val HEADING_ALPHA = 0.20
    }
}
