package ar.brusan.moodtime

import android.Manifest
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import androidx.work.Constraints
import androidx.work.ExistingPeriodicWorkPolicy
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequestBuilder
import androidx.work.PeriodicWorkRequestBuilder
import androidx.work.WorkManager
import androidx.work.Worker
import androidx.work.WorkerParameters
import org.json.JSONArray
import org.json.JSONObject
import java.net.HttpURLConnection
import java.net.URL
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlin.math.roundToInt

/**
 * Lightweight background weather sync worker (zero extra network deps).
 * Fetches Open-Meteo for the last saved city, refreshes the Home Screen widget,
 * and posts cooldown-gated severe weather notifications when enabled & permitted.
 */
class WeatherSyncWorker(
    appContext: Context,
    workerParams: WorkerParameters,
) : Worker(appContext, workerParams) {

    override fun doWork(): Result {
        val prefs = MoodtimeWidgetProvider.prefs(applicationContext)
        val lat = MoodtimeWidgetProvider.readDouble(prefs, MoodtimeWidgetProvider.KEY_LAT)
        val lon = MoodtimeWidgetProvider.readDouble(prefs, MoodtimeWidgetProvider.KEY_LON)
        if (lat == null || lon == null) {
            return Result.success()
        }

        val unit = prefs.getString(MoodtimeWidgetProvider.KEY_UNIT, "C") ?: "C"
        val lang = prefs.getString(MoodtimeWidgetProvider.KEY_LANG, null)
            ?.lowercase(Locale.ROOT)
            ?.takeIf { it == "es" || it == "en" }
            ?: if (Locale.getDefault().language == "es") "es" else "en"
        val city = prefs.getString(MoodtimeWidgetProvider.KEY_CITY, null)
            ?.takeIf { it.isNotBlank() }
            ?: applicationContext.getString(R.string.widget_placeholder_city)

        val payload = fetchForecast(lat, lon) ?: return Result.retry()

        return try {
            val current = payload.getJSONObject("current")
            val hourly = payload.optJSONObject("hourly")
            val daily = payload.optJSONObject("daily")

            val timeIso = current.optString("time", "")
            val tempC = current.optDouble("temperature_2m", Double.NaN)
            val isDay = current.optInt("is_day", 1)
            val weatherCode = current.optInt("weather_code", 0)
            val windSpeed = current.optDouble("wind_speed_10m", 0.0)
            val windGusts = current.optDouble("wind_gusts_10m", 0.0)

            val hourlyTimes = hourly?.optJSONArray("time")
            val curIdx = findCurrentHourIndex(hourlyTimes, timeIso)
            val hourlyRain = optDoubleAt(hourly?.optJSONArray("precipitation_probability"), curIdx)
            val hourlyUv = optDoubleAt(hourly?.optJSONArray("uv_index"), curIdx)
            val currentUv = current.optDouble("uv_index", Double.NaN)
                .takeIf { it.isFinite() }
                ?: hourlyUv
                ?: 0.0

            val sunriseIso = optStringAt(daily?.optJSONArray("sunrise"), 0)
            val sunsetIso = optStringAt(daily?.optJSONArray("sunset"), 0)
            val maxTempC = optDoubleAt(daily?.optJSONArray("temperature_2m_max"), 0)
            val minTempC = optDoubleAt(daily?.optJSONArray("temperature_2m_min"), 0)
            val dailyRainMax = optDoubleAt(daily?.optJSONArray("precipitation_probability_max"), 0)
            val rainProb = (hourlyRain ?: dailyRainMax ?: 0.0).coerceIn(0.0, 100.0)
            val alertRainProb = maxOf(rainProb, dailyRainMax ?: 0.0)

            val stageId = resolveStage(
                weatherCode = weatherCode,
                isDay = isDay,
                localTimeIso = timeIso,
                sunriseIso = sunriseIso,
                sunsetIso = sunsetIso,
                windSpeed = windSpeed,
                windGusts = windGusts,
            )
            val stageMeta = stageMetadata(stageId, lang)

            val displayTemp = tempC.takeIf { it.isFinite() }?.let { convertTemp(it, unit) }
            val displayMin = minTempC?.let { convertTemp(it, unit) }
            val displayMax = maxTempC?.let { convertTemp(it, unit) }

            val updateMap = mapOf<String, Any?>(
                MoodtimeWidgetProvider.KEY_CITY to city,
                MoodtimeWidgetProvider.KEY_TEMP to displayTemp,
                MoodtimeWidgetProvider.KEY_STAGE_ID to stageId,
                MoodtimeWidgetProvider.KEY_STAGE_INDEX to stageMeta.index,
                MoodtimeWidgetProvider.KEY_STAGE_TITLE to stageMeta.title,
                MoodtimeWidgetProvider.KEY_CONDITION to describeWmoCode(weatherCode, isDay, lang),
                MoodtimeWidgetProvider.KEY_MIN_TEMP to displayMin,
                MoodtimeWidgetProvider.KEY_MAX_TEMP to displayMax,
                MoodtimeWidgetProvider.KEY_WIND to windSpeed,
                MoodtimeWidgetProvider.KEY_RAIN_PROB to rainProb,
                MoodtimeWidgetProvider.KEY_UNIT to unit,
                MoodtimeWidgetProvider.KEY_LANG to lang,
                MoodtimeWidgetProvider.KEY_LAT to lat,
                MoodtimeWidgetProvider.KEY_LON to lon,
                MoodtimeWidgetProvider.KEY_UPDATED_AT to timeIso,
                MoodtimeWidgetProvider.KEY_HEX to stageMeta.hex,
            )

            MoodtimeWidgetProvider.saveWidgetData(applicationContext, updateMap)
            MoodtimeWidgetProvider.updateAllWidgets(applicationContext)

            evaluateAndNotify(
                city = city,
                lang = lang,
                weatherCode = weatherCode,
                rainProb = alertRainProb,
                uvIndex = currentUv,
                stormEnabled = prefs.getBoolean(MoodtimeWidgetProvider.KEY_STORM_ALERTS, true),
                rainEnabled = prefs.getBoolean(MoodtimeWidgetProvider.KEY_RAIN_ALERTS, true),
                uvEnabled = prefs.getBoolean(MoodtimeWidgetProvider.KEY_HIGH_UV_ALERTS, true),
            )

            Result.success()
        } catch (_: Exception) {
            Result.retry()
        }
    }

    private fun fetchForecast(lat: Double, lon: Double): JSONObject? {
        val urlString = "https://api.open-meteo.com/v1/forecast" +
            "?latitude=$lat&longitude=$lon" +
            "&current=temperature_2m,apparent_temperature,relative_humidity_2m,is_day," +
            "weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m," +
            "wind_gusts_10m,uv_index" +
            "&hourly=precipitation_probability,uv_index" +
            "&daily=weather_code,temperature_2m_max,temperature_2m_min," +
            "precipitation_probability_max,uv_index_max,sunrise,sunset," +
            "wind_speed_10m_max,wind_gusts_10m_max" +
            "&timezone=auto&forecast_days=1"

        var connection: HttpURLConnection? = null
        return try {
            connection = (URL(urlString).openConnection() as HttpURLConnection).apply {
                requestMethod = "GET"
                connectTimeout = 10_000
                readTimeout = 15_000
                setRequestProperty("User-Agent", "Moodtime/1.0 (info.brusan@gmail.com)")
                setRequestProperty("Accept", "application/json")
            }
            if (connection.responseCode !in 200..299) {
                null
            } else {
                val body = connection.inputStream.bufferedReader().use { it.readText() }
                JSONObject(body)
            }
        } catch (_: Exception) {
            null
        } finally {
            connection?.disconnect()
        }
    }

    private fun evaluateAndNotify(
        city: String,
        lang: String,
        weatherCode: Int,
        rainProb: Double,
        uvIndex: Double,
        stormEnabled: Boolean,
        rainEnabled: Boolean,
        uvEnabled: Boolean,
    ) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            val granted = ContextCompat.checkSelfPermission(
                applicationContext,
                Manifest.permission.POST_NOTIFICATIONS,
            ) == PackageManager.PERMISSION_GRANTED
            if (!granted) return
        }

        val prefs = MoodtimeWidgetProvider.prefs(applicationContext)
        val now = System.currentTimeMillis()
        val isEs = lang == "es"

        if (stormEnabled && weatherCode in THUNDER_CODES) {
            val last = prefs.getLong(MoodtimeWidgetProvider.KEY_LAST_ALERT_STORM, 0L)
            if (now - last >= ALERT_COOLDOWN_MS) {
                val title = if (isEs) "Tormenta en $city" else "Storm alert in $city"
                val body = if (isEs) {
                    "Condiciones de tormenta eléctrica detectadas. Mantené resguardo."
                } else {
                    "Thunderstorm activity detected. Stay sheltered."
                }
                postAlert(NOTIFICATION_STORM_ID, title, body)
                prefs.edit().putLong(MoodtimeWidgetProvider.KEY_LAST_ALERT_STORM, now).apply()
            }
        }

        if (rainEnabled && rainProb >= 70.0) {
            val last = prefs.getLong(MoodtimeWidgetProvider.KEY_LAST_ALERT_RAIN, 0L)
            if (now - last >= ALERT_COOLDOWN_MS) {
                val pct = rainProb.roundToInt()
                val title = if (isEs) "Lluvia probable en $city" else "High rain risk in $city"
                val body = if (isEs) {
                    "Probabilidad de lluvia del $pct%."
                } else {
                    "Rain probability reached $pct%."
                }
                postAlert(NOTIFICATION_RAIN_ID, title, body)
                prefs.edit().putLong(MoodtimeWidgetProvider.KEY_LAST_ALERT_RAIN, now).apply()
            }
        }

        if (uvEnabled && uvIndex >= 8.0) {
            val last = prefs.getLong(MoodtimeWidgetProvider.KEY_LAST_ALERT_UV, 0L)
            if (now - last >= ALERT_COOLDOWN_MS) {
                val uvLabel = uvIndex.roundToInt()
                val title = if (isEs) "UV extremo en $city" else "Extreme UV in $city"
                val body = if (isEs) {
                    "Índice UV $uvLabel. Evitá la exposición solar directa."
                } else {
                    "UV index $uvLabel. Limit direct sun exposure."
                }
                postAlert(NOTIFICATION_UV_ID, title, body)
                prefs.edit().putLong(MoodtimeWidgetProvider.KEY_LAST_ALERT_UV, now).apply()
            }
        }
    }

    private fun postAlert(notificationId: Int, title: String, body: String) {
        ensureAlertChannel()
        val intent = Intent(applicationContext, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pendingIntent = PendingIntent.getActivity(
            applicationContext,
            notificationId,
            intent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val notification = NotificationCompat.Builder(applicationContext, CHANNEL_ALERTS_ID)
            .setSmallIcon(R.drawable.ic_stat_moodtime)
            .setColor(0xFFD4A359.toInt())
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(NotificationCompat.BigTextStyle().bigText(body))
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setAutoCancel(true)
            .setContentIntent(pendingIntent)
            .build()

        try {
            NotificationManagerCompat.from(applicationContext).notify(notificationId, notification)
        } catch (_: SecurityException) {
            // Permission revoked between check and notify.
        }
    }

    private fun ensureAlertChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = applicationContext.getSystemService(Context.NOTIFICATION_SERVICE)
            as? NotificationManager ?: return
        val existing = manager.getNotificationChannel(CHANNEL_ALERTS_ID)
        if (existing != null) return

        val channel = NotificationChannel(
            CHANNEL_ALERTS_ID,
            applicationContext.getString(R.string.channel_alerts_name),
            NotificationManager.IMPORTANCE_HIGH,
        ).apply {
            description = applicationContext.getString(R.string.channel_alerts_desc)
            enableVibration(true)
        }
        manager.createNotificationChannel(channel)
    }

    private fun convertTemp(celsius: Double, unit: String): Double {
        return if (unit.equals("F", ignoreCase = true)) {
            celsius * 9.0 / 5.0 + 32.0
        } else {
            celsius
        }
    }

    private fun findCurrentHourIndex(hourlyTimes: JSONArray?, currentTimeIso: String): Int {
        if (hourlyTimes == null || hourlyTimes.length() == 0) return 0
        if (currentTimeIso.length >= 13) {
            val prefix = currentTimeIso.substring(0, 13)
            for (i in 0 until hourlyTimes.length()) {
                val entry = hourlyTimes.optString(i, "")
                if (entry.startsWith(prefix)) return i
            }
        }
        return 0
    }

    private fun optDoubleAt(array: JSONArray?, index: Int): Double? {
        if (array == null || index < 0 || index >= array.length()) return null
        if (array.isNull(index)) return null
        return array.optDouble(index, Double.NaN).takeIf { it.isFinite() }
    }

    private fun optStringAt(array: JSONArray?, index: Int): String? {
        if (array == null || index < 0 || index >= array.length()) return null
        return array.optString(index, "").takeIf { it.isNotBlank() }
    }

    private fun parseMinutes(isoString: String?): Int? {
        if (isoString.isNullOrBlank()) return null
        val match = Regex("T(\\d{2}):(\\d{2})").find(isoString) ?: return null
        val hours = match.groupValues[1].toIntOrNull() ?: return null
        val mins = match.groupValues[2].toIntOrNull() ?: return null
        return hours * 60 + mins
    }

    private fun resolveStage(
        weatherCode: Int,
        isDay: Int,
        localTimeIso: String?,
        sunriseIso: String?,
        sunsetIso: String?,
        windSpeed: Double,
        windGusts: Double,
    ): String {
        if (weatherCode in THUNDER_CODES) return "tormenta"
        if (weatherCode in SNOW_CODES) return "nieve"
        if (weatherCode in RAIN_CODES) return "lluvia"
        if (weatherCode in FOG_CODES) return "niebla"
        if (windSpeed >= 38.0 || windGusts >= 55.0) return "viento"
        if (weatherCode == 3) return "cubierto"

        val nowMin = parseMinutes(localTimeIso)
        val riseMin = parseMinutes(sunriseIso)
        val setMin = parseMinutes(sunsetIso)

        if (isDay == 0) {
            if (nowMin != null && riseMin != null && nowMin >= riseMin - 45 && nowMin < riseMin) {
                return "amanecer"
            }
            return "noche"
        }

        if (nowMin != null && riseMin != null && nowMin >= riseMin && nowMin <= riseMin + 105) {
            return "amanecer"
        }
        if (weatherCode == 0) return "despejado"
        if (weatherCode == 1 && nowMin != null && setMin != null && nowMin >= setMin - 150) {
            return "despejado"
        }
        if (weatherCode == 1 || weatherCode == 2) return "parcial"
        return "cubierto"
    }

    private data class StageMeta(val index: String, val title: String, val hex: String)

    private fun stageMetadata(stageId: String, lang: String): StageMeta {
        val es = lang == "es"
        return when (stageId) {
            "amanecer" -> StageMeta("01", if (es) "AMANECER SERENO" else "SERENE DAWN", "#24201B")
            "despejado" -> StageMeta("02", if (es) "DÍA DESPEJADO" else "CLEAR DAY", "#D4A359")
            "parcial" -> StageMeta("03", if (es) "NUBES DISPERSAS" else "SCATTERED CLOUDS", "#2589BD")
            "cubierto" -> StageMeta("04", if (es) "CIELO CUBIERTO" else "OVERCAST SKY", "#1E1B17")
            "niebla" -> StageMeta("05", if (es) "NIEBLA DENSA" else "DENSE FOG", "#24201B")
            "lluvia" -> StageMeta("06", if (es) "LLUVIA CONSTANTE" else "STEADY RAIN", "#2589BD")
            "tormenta" -> StageMeta("07", if (es) "TORMENTA ELÉCTRICA" else "THUNDERSTORM", "#121110")
            "nieve" -> StageMeta("08", if (es) "NEVADA INTENSA" else "HEAVY SNOW", "#F4F1EA")
            "viento" -> StageMeta("09", if (es) "VIENTO FUERTE" else "STRONG WIND", "#24201B")
            "noche" -> StageMeta("10", if (es) "NOCHE DESPEJADA" else "CLEAR NIGHT", "#121110")
            else -> StageMeta("04", if (es) "CIELO CUBIERTO" else "OVERCAST SKY", "#1E1B17")
        }
    }

    private fun describeWmoCode(code: Int, isDay: Int, lang: String): String {
        val es = lang == "es"
        return when (code) {
            0 -> if (es) (if (isDay == 0) "Noche despejada" else "Despejado") else (if (isDay == 0) "Clear night" else "Clear")
            1 -> if (es) "Mayormente despejado" else "Mostly clear"
            2 -> if (es) (if (isDay == 0) "Algo nublado" else "Parcialmente nublado") else "Partly cloudy"
            3 -> if (es) "Cubierto" else "Overcast"
            45 -> if (es) "Niebla" else "Fog"
            48 -> if (es) "Niebla con escarcha" else "Freezing fog"
            51, 53, 55 -> if (es) "Llovizna" else "Drizzle"
            56, 57 -> if (es) "Llovizna helada" else "Freezing drizzle"
            61 -> if (es) "Lluvia leve" else "Light rain"
            63 -> if (es) "Lluvia moderada" else "Moderate rain"
            65 -> if (es) "Lluvia intensa" else "Heavy rain"
            66, 67 -> if (es) "Lluvia helada" else "Freezing rain"
            71, 73, 75, 77 -> if (es) "Nieve" else "Snow"
            80, 81, 82 -> if (es) "Chaparrones" else "Rain showers"
            85, 86 -> if (es) "Chubascos de nieve" else "Snow showers"
            95 -> if (es) "Tormenta eléctrica" else "Thunderstorm"
            96, 99 -> if (es) "Tormenta con granizo" else "Severe thunderstorm"
            else -> if (es) "Condición variable" else "Variable conditions"
        }
    }

    companion object {
        private const val WORK_NAME_PERIODIC = "moodtime_weather_sync_periodic"
        private const val WORK_NAME_IMMEDIATE = "moodtime_weather_sync_immediate"
        private const val CHANNEL_ALERTS_ID = "moodtime_alerts"
        private const val ALERT_COOLDOWN_MS = 3L * 60L * 60L * 1000L

        private const val NOTIFICATION_STORM_ID = 4101
        private const val NOTIFICATION_RAIN_ID = 4102
        private const val NOTIFICATION_UV_ID = 4103

        private val THUNDER_CODES = setOf(95, 96, 99)
        private val SNOW_CODES = setOf(71, 73, 75, 77, 85, 86)
        private val RAIN_CODES = setOf(51, 53, 55, 56, 57, 61, 63, 65, 66, 67, 80, 81, 82)
        private val FOG_CODES = setOf(45, 48)

        fun schedulePeriodic(context: Context) {
            val constraints = Constraints.Builder()
                .setRequiredNetworkType(NetworkType.CONNECTED)
                .build()
            val request = PeriodicWorkRequestBuilder<WeatherSyncWorker>(30, TimeUnit.MINUTES)
                .setConstraints(constraints)
                .build()
            WorkManager.getInstance(context).enqueueUniquePeriodicWork(
                WORK_NAME_PERIODIC,
                ExistingPeriodicWorkPolicy.UPDATE,
                request,
            )
        }

        fun enqueueImmediate(context: Context) {
            val constraints = Constraints.Builder()
                .setRequiredNetworkType(NetworkType.CONNECTED)
                .build()
            val request = OneTimeWorkRequestBuilder<WeatherSyncWorker>()
                .setConstraints(constraints)
                .build()
            WorkManager.getInstance(context).enqueueUniqueWork(
                WORK_NAME_IMMEDIATE,
                ExistingWorkPolicy.REPLACE,
                request,
            )
        }

        fun cancel(context: Context) {
            WorkManager.getInstance(context).cancelUniqueWork(WORK_NAME_PERIODIC)
        }
    }
}
