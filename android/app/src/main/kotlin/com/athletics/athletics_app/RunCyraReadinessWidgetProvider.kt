package com.athletics.athletics_app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.widget.RemoteViews
import org.json.JSONObject
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.TimeZone

class RunCyraReadinessWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidgetView(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        private const val PREFS_NAME = "runcyra_widget_store"
        private const val KEY_PAYLOAD_JSON = "surface_payload_json"
        private const val KEY_EXPORTED_AT = "exported_at"
        private const val KEY_SURFACE_COUNT = "surface_count"

        private fun isoTimestampNow(): String {
            val formatter = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.US)
            formatter.timeZone = TimeZone.getTimeZone("UTC")
            return formatter.format(Date())
        }

        fun savePayloadAndRefresh(
            context: Context,
            payloadJson: String,
            surfaceCount: Int,
        ): Map<String, Any?> {
            val exportedAt = isoTimestampNow()
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .putString(KEY_PAYLOAD_JSON, payloadJson)
                .putString(KEY_EXPORTED_AT, exportedAt)
                .putInt(KEY_SURFACE_COUNT, surfaceCount)
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, RunCyraReadinessWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (widgetId in ids) {
                updateWidgetView(context, manager, widgetId)
            }

            return mapOf(
                "isAvailable" to true,
                "storageMode" to "Android_AppWidget_Prefs",
                "lastExportedAt" to exportedAt,
                "exportedSurfaceCount" to surfaceCount,
                "summary" to "Android Home Screen widget synchronizován ($surfaceCount povrchů)",
            )
        }

        fun readStatus(context: Context): Map<String, Any?> {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val surfaceCount = prefs.getInt(KEY_SURFACE_COUNT, 0)
            val exportedAt = prefs.getString(KEY_EXPORTED_AT, null)
            return mapOf(
                "isAvailable" to true,
                "storageMode" to if (surfaceCount > 0) "Android_AppWidget_Prefs" else "ReadyToExport",
                "lastExportedAt" to exportedAt,
                "exportedSurfaceCount" to surfaceCount,
                "summary" to if (surfaceCount > 0) {
                    "Aktivní Android widget ($surfaceCount povrchů)"
                } else {
                    "Připraveno k exportu widgetů"
                },
            )
        }

        fun clearPayload(context: Context) {
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                .edit()
                .clear()
                .apply()

            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, RunCyraReadinessWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (widgetId in ids) {
                updateWidgetView(context, manager, widgetId)
            }
        }

        internal fun updateWidgetView(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int,
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val rawJson = prefs.getString(KEY_PAYLOAD_JSON, null)

            var recoveryText = "—"
            var primaryMetric = "— km"
            var priorityLabel = context.getString(R.string.widget_default_priority)
            var summary = context.getString(R.string.widget_default_summary)

            if (!rawJson.isNullOrBlank()) {
                try {
                    val root = JSONObject(rawJson)
                    if (root.has("recoveryScore") && !root.isNull("recoveryScore")) {
                        val score = root.optInt("recoveryScore", -1)
                        if (score >= 0) {
                            recoveryText = "$score%"
                        }
                    }
                    val surfaces = root.optJSONArray("surfaces")
                    if (surfaces != null && surfaces.length() > 0) {
                        val first = surfaces.optJSONObject(0)
                        if (first != null) {
                            primaryMetric = first.optString("primaryMetric", primaryMetric)
                            priorityLabel = first.optString("priorityLabel", priorityLabel)
                            summary = first.optString("summary", summary)
                        }
                    }
                } catch (_: Exception) {
                    // Keep localized defaults on malformed JSON.
                }
            }

            val views = RemoteViews(context.packageName, R.layout.runcyra_readiness_widget)
            views.setTextViewText(R.id.widget_recovery_badge, recoveryText)
            views.setTextViewText(R.id.widget_primary_metric, primaryMetric)
            views.setTextViewText(R.id.widget_priority_label, priorityLabel)
            views.setTextViewText(R.id.widget_summary, summary)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                action = Intent.ACTION_MAIN
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val openPendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId * 2,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_root, openPendingIntent)

            val quickRunIntent = Intent(
                Intent.ACTION_VIEW,
                Uri.parse("runcyra://run/quick_start"),
            ).apply {
                setClass(context, MainActivity::class.java)
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val quickRunPendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId * 2 + 1,
                quickRunIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
            views.setOnClickPendingIntent(R.id.widget_quick_run_btn, quickRunPendingIntent)

            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
