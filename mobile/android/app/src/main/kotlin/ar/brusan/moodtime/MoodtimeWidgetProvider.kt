package ar.brusan.moodtime

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Color
import android.widget.RemoteViews
import java.util.Locale
import kotlin.math.roundToInt

/**
 * Moodtime 0px Arena & Silicio Home Screen AppWidget.
 * Displays live atmospheric stage, temperature, city, condition, min/max,
 * wind/rain metadata, and timestamp with tap-to-open and tap-to-refresh actions.
 */
class MoodtimeWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            renderWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == ACTION_REFRESH) {
            WeatherSyncWorker.enqueueImmediate(context)
            updateAllWidgets(context)
        }
    }

    companion object {
        const val PREFS_NAME = "moodtime_widget"
        const val ACTION_REFRESH = "ar.brusan.moodtime.ACTION_REFRESH_WIDGET"

        const val KEY_CITY = "city"
        const val KEY_TEMP = "temp"
        const val KEY_STAGE_ID = "stageId"
        const val KEY_STAGE_INDEX = "stageIndex"
        const val KEY_STAGE_TITLE = "stageTitle"
        const val KEY_CONDITION = "condition"
        const val KEY_MIN_TEMP = "minTemp"
        const val KEY_MAX_TEMP = "maxTemp"
        const val KEY_WIND = "wind"
        const val KEY_RAIN_PROB = "rainProb"
        const val KEY_UNIT = "unit"
        const val KEY_LANG = "lang"
        const val KEY_LAT = "lat"
        const val KEY_LON = "lon"
        const val KEY_UPDATED_AT = "updatedAt"
        const val KEY_HEX = "hex"

        const val KEY_SYNC_ENABLED = "syncEnabled"
        const val KEY_STORM_ALERTS = "stormAlerts"
        const val KEY_RAIN_ALERTS = "rainAlerts"
        const val KEY_HIGH_UV_ALERTS = "highUvAlerts"
        const val KEY_LAST_ALERT_STORM = "lastAlertStormAt"
        const val KEY_LAST_ALERT_RAIN = "lastAlertRainAt"
        const val KEY_LAST_ALERT_UV = "lastAlertUvAt"

        private const val COLOR_DORADO = 0xFFD4A359.toInt()
        private const val COLOR_COBALTO = 0xFF2589BD.toInt()
        private const val COLOR_ARENA = 0xFFF4F1EA.toInt()

        fun prefs(context: Context): SharedPreferences =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        fun saveWidgetData(context: Context, data: Map<*, *>) {
            val editor = prefs(context).edit()
            putStringOrNull(editor, KEY_CITY, data[KEY_CITY])
            putNumberAsString(editor, KEY_TEMP, data[KEY_TEMP])
            putStringOrNull(editor, KEY_STAGE_ID, data[KEY_STAGE_ID])
            putStringOrNull(editor, KEY_STAGE_INDEX, data[KEY_STAGE_INDEX])
            putStringOrNull(editor, KEY_STAGE_TITLE, data[KEY_STAGE_TITLE])
            putStringOrNull(editor, KEY_CONDITION, data[KEY_CONDITION])
            putNumberAsString(editor, KEY_MIN_TEMP, data[KEY_MIN_TEMP])
            putNumberAsString(editor, KEY_MAX_TEMP, data[KEY_MAX_TEMP])
            putNumberAsString(editor, KEY_WIND, data[KEY_WIND])
            putNumberAsString(editor, KEY_RAIN_PROB, data[KEY_RAIN_PROB])
            putStringOrNull(editor, KEY_UNIT, data[KEY_UNIT])
            putStringOrNull(editor, KEY_LANG, data[KEY_LANG])
            putNumberAsString(editor, KEY_LAT, data[KEY_LAT])
            putNumberAsString(editor, KEY_LON, data[KEY_LON])
            putStringOrNull(editor, KEY_UPDATED_AT, data[KEY_UPDATED_AT])
            putStringOrNull(editor, KEY_HEX, data[KEY_HEX])
            editor.apply()
        }

        fun readDouble(prefs: SharedPreferences, key: String): Double? {
            val raw = prefs.all[key] ?: return null
            return when (raw) {
                is Number -> raw.toDouble().takeIf { it.isFinite() }
                is String -> raw.trim().toDoubleOrNull()?.takeIf { it.isFinite() }
                else -> null
            }
        }

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, MoodtimeWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                renderWidget(context, manager, id)
            }
        }

        private fun renderWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val p = prefs(context)
            val views = RemoteViews(context.packageName, R.layout.moodtime_widget)

            val lang = p.getString(KEY_LANG, null)
                ?.lowercase(Locale.ROOT)
                ?.takeIf { it == "es" || it == "en" }
                ?: if (Locale.getDefault().language == "es") "es" else "en"

            val stageId = p.getString(KEY_STAGE_ID, "amanecer") ?: "amanecer"
            val stageIndex = p.getString(KEY_STAGE_INDEX, "01") ?: "01"
            val stageTitle = p.getString(KEY_STAGE_TITLE, null)?.uppercase(Locale.ROOT)
                ?: defaultStageTitle(stageId, lang)
            val city = p.getString(KEY_CITY, null)
                ?.takeIf { it.isNotBlank() }
                ?: context.getString(R.string.widget_placeholder_city)
            val condition = p.getString(KEY_CONDITION, null)
                ?.takeIf { it.isNotBlank() }
                ?: context.getString(R.string.widget_placeholder_condition)

            val temp = readDouble(p, KEY_TEMP)
            val minTemp = readDouble(p, KEY_MIN_TEMP)
            val maxTemp = readDouble(p, KEY_MAX_TEMP)
            val wind = readDouble(p, KEY_WIND)
            val rainProb = readDouble(p, KEY_RAIN_PROB)
            val updatedAt = formatUpdatedTime(p.getString(KEY_UPDATED_AT, null))
            val accentColor = resolveAccentColor(stageId, p.getString(KEY_HEX, null))

            views.setInt(R.id.widget_accent_bar, "setBackgroundColor", accentColor)
            views.setTextViewText(R.id.widget_stage_badge, "$stageIndex · $stageTitle")
            views.setTextViewText(R.id.widget_temp, temp?.let { "${it.roundToInt()}°" } ?: "--°")
            views.setTextViewText(R.id.widget_city, city.uppercase(Locale.ROOT))
            views.setTextViewText(R.id.widget_condition, condition)

            val minMaxText = if (minTemp != null && maxTemp != null) {
                "${minTemp.roundToInt()}° / ${maxTemp.roundToInt()}°"
            } else {
                "--° / --°"
            }
            views.setTextViewText(R.id.widget_minmax, minMaxText)

            val windText = wind?.let { "${it.roundToInt()} km/h" } ?: "-- km/h"
            val rainText = rainProb?.let { "${it.roundToInt()}%" } ?: "--%"
            views.setTextViewText(R.id.widget_meta, "$windText · $rainText")
            views.setTextViewText(R.id.widget_updated, updatedAt)

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPendingIntent = PendingIntent.getActivity(
                context,
                0,
                openIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, openPendingIntent)

            val refreshIntent = Intent(context, MoodtimeWidgetProvider::class.java).apply {
                action = ACTION_REFRESH
            }
            val refreshPendingIntent = PendingIntent.getBroadcast(
                context,
                1,
                refreshIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_refresh_btn, refreshPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }

        private fun resolveAccentColor(stageId: String, rawHex: String?): Int {
            return when (stageId) {
                "parcial", "lluvia" -> COLOR_COBALTO
                "nieve" -> COLOR_ARENA
                "tormenta", "noche", "cubierto", "niebla", "amanecer", "viento", "despejado" ->
                    COLOR_DORADO
                else -> parseVisibleHex(rawHex) ?: COLOR_DORADO
            }
        }

        private fun parseVisibleHex(rawHex: String?): Int? {
            if (rawHex.isNullOrBlank()) return null
            return try {
                val color = Color.parseColor(rawHex.trim())
                val luma = 0.2126 * Color.red(color) +
                    0.7152 * Color.green(color) +
                    0.0722 * Color.blue(color)
                if (luma < 60.0) null else color
            } catch (_: IllegalArgumentException) {
                null
            }
        }

        private fun formatUpdatedTime(raw: String?): String {
            if (raw.isNullOrBlank()) return "--:--"
            val match = Regex("(\\d{2}:\\d{2})").find(raw)
            return match?.groupValues?.get(1) ?: raw.take(5)
        }

        private fun defaultStageTitle(stageId: String, lang: String): String {
            return if (lang == "es") {
                when (stageId) {
                    "amanecer" -> "AMANECER SERENO"
                    "despejado" -> "DÍA DESPEJADO"
                    "parcial" -> "NUBES DISPERSAS"
                    "cubierto" -> "CIELO CUBIERTO"
                    "niebla" -> "NIEBLA DENSA"
                    "lluvia" -> "LLUVIA CONSTANTE"
                    "tormenta" -> "TORMENTA ELÉCTRICA"
                    "nieve" -> "NEVADA INTENSA"
                    "viento" -> "VIENTO FUERTE"
                    "noche" -> "NOCHE DESPEJADA"
                    else -> "ATMÓSFERA"
                }
            } else {
                when (stageId) {
                    "amanecer" -> "SERENE DAWN"
                    "despejado" -> "CLEAR DAY"
                    "parcial" -> "SCATTERED CLOUDS"
                    "cubierto" -> "OVERCAST SKY"
                    "niebla" -> "DENSE FOG"
                    "lluvia" -> "STEADY RAIN"
                    "tormenta" -> "THUNDERSTORM"
                    "nieve" -> "HEAVY SNOW"
                    "viento" -> "STRONG WIND"
                    "noche" -> "CLEAR NIGHT"
                    else -> "ATMOSPHERE"
                }
            }
        }

        private fun putStringOrNull(
            editor: SharedPreferences.Editor,
            key: String,
            value: Any?,
        ) {
            when (value) {
                null -> Unit
                is String -> editor.putString(key, value)
                else -> editor.putString(key, value.toString())
            }
        }

        private fun putNumberAsString(
            editor: SharedPreferences.Editor,
            key: String,
            value: Any?,
        ) {
            when (value) {
                null -> Unit
                is Number -> {
                    val d = value.toDouble()
                    if (d.isFinite()) editor.putString(key, d.toString())
                }
                is String -> {
                    val d = value.trim().toDoubleOrNull()
                    if (d != null && d.isFinite()) editor.putString(key, d.toString())
                }
            }
        }
    }
}
