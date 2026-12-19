package id.grou.grou_widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.content.Intent

/** Widget "Hari ini": kegiatan sekarang/berikutnya dan progres hari ini. */
class TodayWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        WidgetRenderer.renderToday(context, appWidgetManager, appWidgetIds)
    }

    override fun onReceive(context: Context, intent: Intent) {
        super.onReceive(context, intent)
        if (intent.action == WidgetRenderer.ACTION_REFRESH) WidgetRenderer.refreshAll(context)
    }

    override fun onDisabled(context: Context) {
        WidgetRenderer.cancelRefresh(context)
    }
}
