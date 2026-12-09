package com.merabike.mera_bike

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews

/// The home-screen widget. It shows what the app last told it (saved by
/// MainActivity's "updateWidget") and opens the app, or Log refuel straight
/// away. It never wakes up on its own: no timer, no background work.
class MileageWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        render(context, manager, ids)
    }

    companion object {
        private const val PREFS = "merabike_widget"

        /// Saves the summary and redraws every placed widget. [color] tints
        /// the headline by accuracy (amber, mint, lime); null is plain text.
        fun update(context: Context, value: String, detail: String, color: Int?) {
            val editor = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
                .putString("value", value)
                .putString("detail", detail)
            if (color == null) editor.remove("color") else editor.putInt("color", color)
            editor.apply()
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, MileageWidget::class.java))
            if (ids.isNotEmpty()) render(context, manager, ids)
        }

        private fun render(context: Context, manager: AppWidgetManager, ids: IntArray) {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.mileage_widget).apply {
                setTextViewText(
                    R.id.widget_value,
                    prefs.getString("value", null) ?: context.getString(R.string.widget_empty_value),
                )
                setTextColor(
                    R.id.widget_value,
                    if (prefs.contains("color")) prefs.getInt("color", 0)
                    else context.getColor(R.color.merabike_text),
                )
                setTextViewText(
                    R.id.widget_detail,
                    prefs.getString("detail", null) ?: context.getString(R.string.widget_empty_detail),
                )
                setOnClickPendingIntent(R.id.widget_root, launch(context, null, 0))
                setOnClickPendingIntent(
                    R.id.widget_log,
                    launch(context, MainActivity.LOG_REFUEL_ACTION, 1),
                )
            }
            manager.updateAppWidget(ids, views)
        }

        private fun launch(context: Context, action: String?, request: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                this.action = action ?: Intent.ACTION_MAIN
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP
            }
            return PendingIntent.getActivity(
                context,
                request,
                intent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
    }
}
