package com.example.expense_tracker

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/** This month's spending with a budget bar, plus today and what is left. */
class SummaryWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences
    ) {
        appWidgetIds.forEach { widgetId ->
            val over = widgetData.getString("w_over", "0") == "1"
            val progress = widgetData.getString("w_progress", "0")?.toIntOrNull() ?: 0

            val views = RemoteViews(context.packageName, R.layout.widget_summary).apply {
                setTextViewText(
                    R.id.w_label,
                    widgetData.getString("w_label", null) ?: context.getString(R.string.widget_default_label)
                )
                setTextViewText(
                    R.id.w_spent,
                    widgetData.getString("w_spent", null) ?: context.getString(R.string.widget_default_spent)
                )
                setTextViewText(R.id.w_today, widgetData.getString("w_today", "") ?: "")
                setTextViewText(R.id.w_left_label, widgetData.getString("w_left_label", "Left") ?: "Left")
                setTextViewText(R.id.w_left, widgetData.getString("w_left", "") ?: "")
                setTextColor(
                    R.id.w_left,
                    context.getColor(if (over) R.color.widget_expense else R.color.widget_income)
                )
                setProgressBar(R.id.w_progress, 100, progress, false)

                // Tap anywhere: open the app. The red + button: add an expense.
                setOnClickPendingIntent(
                    R.id.widget_root,
                    HomeWidgetLaunchIntent.getActivity(
                        context, MainActivity::class.java, Uri.parse("expensetracker://open")
                    )
                )
                setOnClickPendingIntent(
                    R.id.btn_add,
                    HomeWidgetLaunchIntent.getActivity(
                        context, MainActivity::class.java, Uri.parse("expensetracker://add-expense")
                    )
                )
            }
            appWidgetManager.updateAppWidget(widgetId, views)
        }
    }
}