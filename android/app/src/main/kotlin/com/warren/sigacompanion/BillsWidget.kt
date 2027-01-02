package com.warren.sigacompanion

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Bundle
import android.util.Log
import android.view.View
import android.widget.RemoteViews
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import java.time.LocalDate
import java.time.ZoneId
import org.json.JSONArray
import org.json.JSONObject

/// The home screen widget. The app hands over ready-made pages, each with the
/// day it starts; see widget_pages.dart. All that is decided here is which page
/// today needs, and how much of it fits.
class BillsWidget : AppWidgetProvider() {
    /// Also gets the alarm for the next page, and a restart or a changed clock.
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            NEXT_PAGE,
            Intent.ACTION_BOOT_COMPLETED,
            Intent.ACTION_TIME_CHANGED,
            Intent.ACTION_TIMEZONE_CHANGED -> showAll(context)
            else -> super.onReceive(context, intent)
        }
    }

    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) = showAll(context)

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        options: Bundle,
    ) = showAll(context)

    /// The last widget was removed.
    override fun onDisabled(context: Context) =
        context.getSystemService(AlarmManager::class.java).cancel(nextPageIntent(context))

    companion object {
        private const val TAG = "BillsWidget"
        private const val NEXT_PAGE = "com.warren.sigacompanion.NEXT_WIDGET_PAGE"
        private const val PAGES = "pages"

        /// Used by home_widget.dart.
        fun connect(context: Context, messenger: BinaryMessenger) {
            MethodChannel(messenger, "com.warren.sigacompanion/widget")
                .setMethodCallHandler { call, result ->
                    if (call.method != "show") {
                        result.notImplemented()
                        return@setMethodCallHandler
                    }
                    saved(context).edit().putString(PAGES, call.arguments as String).apply()
                    showAll(context)
                    result.success(null)
                }
        }

        private fun saved(context: Context) =
            context.getSharedPreferences("bills_widget", Context.MODE_PRIVATE)

        private fun showAll(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, BillsWidget::class.java))
            if (ids.isEmpty()) return

            val pages = readPages(context)
            val starts = pages.map { it.optString("from") }
            val index = pageFor(starts, LocalDate.now().toString())
            for (id in ids) {
                manager.updateAppWidget(id, views(context, pages[index], manager.getAppWidgetOptions(id)))
            }
            waitForNextPage(context, starts.getOrNull(index + 1))
        }

        private fun readPages(context: Context): List<JSONObject> {
            try {
                val pages = JSONArray(saved(context).getString(PAGES, null) ?: "[]")
                if (pages.length() > 0) return List(pages.length(), pages::getJSONObject)
            } catch (error: Exception) {
                Log.w(TAG, "The saved pages could not be read.", error)
            }
            // The app has not been opened since it got a widget.
            return listOf(
                JSONObject()
                    .put("headline", context.getString(R.string.widget_open_app))
                    .put("detail", context.getString(R.string.widget_open_app_detail)),
            )
        }

        /// An alarm that may be late needs no permission. It does not wake the
        /// phone: the widget only has to be right once someone looks at it.
        private fun waitForNextPage(context: Context, start: String?) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            val intent = nextPageIntent(context)
            // A date that makes no sense must not stop the widget.
            val day = start?.let { runCatching { LocalDate.parse(it) }.getOrNull() }
            if (day == null) {
                alarms.cancel(intent)
                return
            }
            val time = day.atStartOfDay(ZoneId.systemDefault()).plusMinutes(1)
            alarms.set(AlarmManager.RTC, time.toInstant().toEpochMilli(), intent)
        }

        private fun nextPageIntent(context: Context) = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, BillsWidget::class.java).setAction(NEXT_PAGE),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        /// A widget is lower when the phone is on its side.
        private fun views(context: Context, page: JSONObject, size: Bundle) = RemoteViews(
            views(context, page, size.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT)),
            views(context, page, size.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)),
        )

        private fun views(context: Context, page: JSONObject, height: Int): RemoteViews {
            val views = RemoteViews(context.packageName, R.layout.bills_widget)
            val headline = page.optString("headline")
            views.setTextViewText(R.id.widget_headline, headline)

            var room = linesThatFit(height, context.resources.configuration.fontScale)
            // What matters most gets the room first.
            for ((view, key) in listOf(
                R.id.widget_overdue to "overdue",
                // Without it, a total beside one account's name could mislead.
                R.id.widget_label to "label",
                R.id.widget_detail to "detail",
            )) {
                val text = page.optString(key)
                val fits = text.isNotEmpty() && room > 0
                if (fits) room--
                views.setTextViewText(view, text)
                views.setViewVisibility(view, if (fits) View.VISIBLE else View.GONE)
            }

            // Screen readers get all of it, whatever the size.
            views.setContentDescription(
                R.id.widget_root,
                listOf(page.optString("label"), headline, page.optString("overdue"), page.optString("detail"))
                    .filter { it.isNotEmpty() }
                    .joinToString(". "),
            )
            context.packageManager.getLaunchIntentForPackage(context.packageName)?.let {
                views.setOnClickPendingIntent(
                    R.id.widget_root,
                    PendingIntent.getActivity(context, 0, it, PendingIntent.FLAG_IMMUTABLE),
                )
            }
            return views
        }
    }
}

/// The last page that has started. Days are written like "2026-12-25", so they
/// sort as text; the first page starts with "", before all of them.
internal fun pageFor(starts: List<String>, today: String): Int =
    starts.indexOfLast { it <= today }.coerceAtLeast(0)

/// How many small lines fit above and below the headline, in a widget [height]
/// dp high. All of them when the home screen does not say how high it is.
internal fun linesThatFit(height: Int, fontScale: Float): Int =
    if (height <= 0) 3 else ((height - 24 - 28 * fontScale) / (20 * fontScale)).toInt()
