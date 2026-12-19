package id.grou.grou_widget

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context

/**
 * Widget "Catat pengeluaran": membuka aplikasi langsung ke formulir
 * pengeluaran. Tidak menampilkan angka keuangan apa pun, karena bagian
 * Keuangan bisa dikunci.
 */
class QuickExpenseWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        WidgetRenderer.renderExpense(context, appWidgetManager, appWidgetIds)
    }
}
