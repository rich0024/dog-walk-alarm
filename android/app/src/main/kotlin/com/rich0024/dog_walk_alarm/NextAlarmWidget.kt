package com.rich0024.dog_walk_alarm

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** Home screen widget: the next alarm, with the chosen dog asleep. The app
 *  writes the values (lib/services/home_screen_widget.dart). */
class NextAlarmWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        val dog = (widgetData.getString("dog", null) ?: "bichon").lowercase()
        var image = context.resources.getIdentifier(
            "widget_dog_$dog", "drawable", context.packageName)
        if (image == 0) image = R.drawable.widget_dog_bichon
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.next_alarm_widget).apply {
                setTextViewText(R.id.widget_time, widgetData.getString("next_time", null) ?: "No alarm")
                setTextViewText(R.id.widget_when, widgetData.getString("next_when", null) ?: "Tap to set one")
                setTextViewText(R.id.widget_line, widgetData.getString("dog_line", null) ?: "Zzz")
                setImageViewResource(R.id.widget_dog, image)
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(context, MainActivity::class.java))
            }
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
