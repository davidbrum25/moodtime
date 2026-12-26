package ar.brusan.moodtime

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import androidx.core.view.WindowCompat
import androidx.core.view.WindowInsetsControllerCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Moodtime Android host activity.
 * Configures Edge-to-Edge layout and bridges native sensors, MediaStore export,
 * AppWidget data sync/pinning, and WorkManager background refresh.
 */
class MainActivity : FlutterActivity() {

    private val mainHandler = Handler(Looper.getMainLooper())
    private val ioExecutor = Executors.newSingleThreadExecutor()

    private var sensors: MoodtimeSensors? = null
    private var sensorEventSink: EventChannel.EventSink? = null
    private var isSensorStreamActive = false

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        WindowCompat.setDecorFitsSystemWindows(window, false)
        val insetsController = WindowInsetsControllerCompat(window, window.decorView)
        insetsController.isAppearanceLightStatusBars = false
        insetsController.isAppearanceLightNavigationBars = false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val sensorManager = MoodtimeSensors(this)
        sensors = sensorManager

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            NATIVE_CHANNEL,
        ).setMethodCallHandler { call, result ->
            handleMethodCall(call, result, sensorManager)
        }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            SENSORS_CHANNEL,
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sensorEventSink = events
                    isSensorStreamActive = events != null
                    if (events != null) {
                        sensorManager.start { snapshot ->
                            sensorEventSink?.success(snapshot)
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    isSensorStreamActive = false
                    sensorEventSink = null
                    sensorManager.stop()
                }
            },
        )
    }

    private fun handleMethodCall(
        call: MethodCall,
        result: MethodChannel.Result,
        sensorManager: MoodtimeSensors,
    ) {
        when (call.method) {
            "getSensorCapabilities" -> {
                result.success(sensorManager.capabilities())
            }

            "updateWidgetData" -> {
                val payload = call.arguments as? Map<*, *>
                if (payload == null) {
                    result.error("INVALID_ARGS", "Expected map payload for updateWidgetData", null)
                    return
                }
                MoodtimeWidgetProvider.saveWidgetData(this, payload)
                MoodtimeWidgetProvider.updateAllWidgets(this)
                result.success(true)
            }

            "saveImageToGallery" -> {
                val args = call.arguments as? Map<*, *>
                val bytes = args?.get("bytes") as? ByteArray
                val filename = args?.get("filename") as? String
                    ?: "moodtime_poster_${System.currentTimeMillis()}.png"
                if (bytes == null || bytes.isEmpty()) {
                    result.success(false)
                    return
                }
                ioExecutor.execute {
                    val saved = MediaStoreSaver.savePng(applicationContext, bytes, filename)
                    mainHandler.post { result.success(saved) }
                }
            }

            "scheduleBackgroundSync" -> {
                val args = call.arguments as? Map<*, *> ?: emptyMap<String, Any?>()
                val enabled = (args["enabled"] ?: args["syncEnabled"]) as? Boolean ?: true
                val prefs = MoodtimeWidgetProvider.prefs(this)
                val editor = prefs.edit()
                    .putBoolean(MoodtimeWidgetProvider.KEY_SYNC_ENABLED, enabled)
                (args["stormAlerts"] as? Boolean)?.let {
                    editor.putBoolean(MoodtimeWidgetProvider.KEY_STORM_ALERTS, it)
                }
                (args["rainAlerts"] as? Boolean)?.let {
                    editor.putBoolean(MoodtimeWidgetProvider.KEY_RAIN_ALERTS, it)
                }
                (args["highUvAlerts"] as? Boolean)?.let {
                    editor.putBoolean(MoodtimeWidgetProvider.KEY_HIGH_UV_ALERTS, it)
                }
                editor.apply()

                if (args.containsKey("lat") || args.containsKey("lon") ||
                    args.containsKey("city") || args.containsKey("unit") ||
                    args.containsKey("lang")
                ) {
                    MoodtimeWidgetProvider.saveWidgetData(this, args)
                }

                if (enabled) {
                    WeatherSyncWorker.schedulePeriodic(this)
                } else {
                    WeatherSyncWorker.cancel(this)
                }
                result.success(true)
            }

            "requestPinWidget" -> {
                result.success(requestPinMoodtimeWidget())
            }

            else -> result.notImplemented()
        }
    }

    private fun requestPinMoodtimeWidget(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
        val appWidgetManager = AppWidgetManager.getInstance(this)
        if (!appWidgetManager.isRequestPinAppWidgetSupported) return false
        val provider = ComponentName(this, MoodtimeWidgetProvider::class.java)
        return appWidgetManager.requestPinAppWidget(provider, null, null)
    }

    override fun onPause() {
        sensors?.stop()
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        val sink = sensorEventSink
        if (isSensorStreamActive && sink != null) {
            sensors?.start { snapshot ->
                sensorEventSink?.success(snapshot)
            }
        }
    }

    override fun onDestroy() {
        isSensorStreamActive = false
        sensorEventSink = null
        sensors?.stop()
        sensors = null
        ioExecutor.shutdown()
        super.onDestroy()
    }

    companion object {
        const val NATIVE_CHANNEL = "ar.brusan.moodtime/native"
        const val SENSORS_CHANNEL = "ar.brusan.moodtime/sensors"
    }
}
