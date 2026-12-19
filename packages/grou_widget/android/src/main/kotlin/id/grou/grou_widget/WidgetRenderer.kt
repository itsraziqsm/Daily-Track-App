package id.grou.grou_widget

import android.app.AlarmManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.res.ColorStateList
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject
import java.util.Calendar
import java.util.Locale
import java.util.TimeZone

/**
 * Menggambar kedua widget dari data yang dikirim aplikasi (lihat
 * `lib/services/home_widget_sync.dart`).
 *
 * Datanya berisi jadwal beberapa hari ke depan beserta offset zona waktu
 * aplikasi, jadi kegiatan "sekarang/berikutnya" dihitung di sini dari jam
 * perangkat. Widget dijadwalkan menyegarkan diri pada batas kegiatan
 * berikutnya lewat alarm inexact (tanpa izin alarm presis).
 */
object WidgetRenderer {
    private const val PREFS = "grou_widget"
    private const val KEY_DATA = "data"

    const val ACTION_REFRESH = "id.grou.grou_widget.REFRESH"
    const val ACTION_OPEN = "id.grou.grou_widget.OPEN"
    const val EXTRA_ACTION = "grou_widget_action"

    private const val REQUEST_TODAY = 1
    private const val REQUEST_EXPENSE = 2
    private const val REQUEST_ALARM = 3

    // Warna bawaan bila tema belum pernah dikirim.
    private const val DEFAULT_BG = 0xFF26201A.toInt()
    private const val DEFAULT_FG = 0xFFF7F1E6.toInt()
    private const val DEFAULT_ACCENT = 0xFFF2A93B.toInt()

    private class Act(val title: String, val start: Int, val end: Int, val status: String?)
    private class Day(val date: String, val off: Boolean, val note: String?, val acts: List<Act>)
    private class Data(
        val tzMinutes: Int,
        val locked: Boolean,
        val bg: Int,
        val fg: Int,
        val accent: Int,
        val onAccent: Int,
        val days: List<Day>,
    )

    fun save(context: Context, json: String?) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY_DATA, json).apply()
        refreshAll(context)
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        renderToday(context, manager, manager.getAppWidgetIds(ComponentName(context, TodayWidgetProvider::class.java)))
        renderExpense(context, manager, manager.getAppWidgetIds(ComponentName(context, QuickExpenseWidgetProvider::class.java)))
    }

    private fun load(context: Context): Data? {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY_DATA, null) ?: return null
        return try {
            val o = JSONObject(raw)
            val colors = o.optJSONObject("colors")
            val days = ArrayList<Day>()
            val arr = o.getJSONArray("days")
            for (i in 0 until arr.length()) {
                val d = arr.getJSONObject(i)
                val acts = ArrayList<Act>()
                val list = d.getJSONArray("acts")
                for (j in 0 until list.length()) {
                    val a = list.getJSONObject(j)
                    acts.add(
                        Act(
                            a.getString("t"),
                            a.getInt("s"),
                            a.getInt("e"),
                            if (a.isNull("st")) null else a.getString("st"),
                        )
                    )
                }
                days.add(
                    Day(
                        d.getString("date"),
                        d.optBoolean("off", false),
                        if (d.isNull("note")) null else d.optString("note"),
                        acts,
                    )
                )
            }
            Data(
                tzMinutes = o.optInt("tz", 420),
                locked = o.optBoolean("locked", false),
                bg = colors?.optLong("bg", DEFAULT_BG.toLong())?.toInt() ?: DEFAULT_BG,
                fg = colors?.optLong("fg", DEFAULT_FG.toLong())?.toInt() ?: DEFAULT_FG,
                accent = colors?.optLong("accent", DEFAULT_ACCENT.toLong())?.toInt() ?: DEFAULT_ACCENT,
                onAccent = colors?.optLong("onAccent", DEFAULT_BG.toLong())?.toInt() ?: DEFAULT_BG,
                days = days,
            )
        } catch (e: Exception) {
            null
        }
    }

    /** Membuka aplikasi dengan [action]; diterima GrouWidgetPlugin. */
    private fun openApp(context: Context, action: String, requestCode: Int): PendingIntent? {
        val launch = context.packageManager.getLaunchIntentForPackage(context.packageName) ?: return null
        val component = launch.component ?: return null
        // Aksi selain MAIN supaya intent tidak dianggap "buka dari launcher"
        // (yang hanya membawa task ke depan tanpa mengirim intent baru).
        val intent = Intent(ACTION_OPEN).apply {
            setComponent(component)
            putExtra(EXTRA_ACTION, action)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        return PendingIntent.getActivity(context, requestCode, intent, immutableFlags())
    }

    private fun immutableFlags(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        } else {
            PendingIntent.FLAG_UPDATE_CURRENT
        }

    private fun alpha(color: Int, a: Float): Int = (color and 0x00FFFFFF) or ((a * 255).toInt() shl 24)

    private fun hhmm(minutes: Int): String {
        val m = ((minutes % 1440) + 1440) % 1440
        return String.format(Locale.US, "%02d.%02d", m / 60, m % 60)
    }

    private fun isRunning(a: Act, now: Int): Boolean =
        if (a.end > a.start) now >= a.start && now < a.end else now >= a.start || now < a.end

    private val weekdays = arrayOf("Minggu", "Senin", "Selasa", "Rabu", "Kamis", "Jumat", "Sabtu")

    fun renderToday(context: Context, manager: AppWidgetManager, ids: IntArray) {
        if (ids.isEmpty()) return
        val data = load(context)
        val views = RemoteViews(context.packageName, R.layout.grou_widget_today)
        val bg = data?.bg ?: DEFAULT_BG
        val fg = data?.fg ?: DEFAULT_FG
        val accent = data?.accent ?: DEFAULT_ACCENT
        views.setInt(R.id.grou_widget_bg, "setColorFilter", bg)
        views.setTextColor(R.id.grou_widget_label, alpha(fg, 0.62f))
        views.setTextColor(R.id.grou_widget_count, fg)
        views.setTextColor(R.id.grou_widget_title, fg)
        views.setTextColor(R.id.grou_widget_time, alpha(fg, 0.78f))
        openApp(context, "open_today", REQUEST_TODAY)?.let { views.setOnClickPendingIntent(R.id.grou_widget_root, it) }

        // Waktu sekarang menurut zona aplikasi (offset tetap, tanpa DST).
        val tz = data?.tzMinutes ?: 420
        val cal = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
        cal.timeInMillis = System.currentTimeMillis() + tz * 60_000L
        val todayKey = String.format(
            Locale.US, "%04d-%02d-%02d",
            cal.get(Calendar.YEAR), cal.get(Calendar.MONTH) + 1, cal.get(Calendar.DAY_OF_MONTH),
        )
        val now = cal.get(Calendar.HOUR_OF_DAY) * 60 + cal.get(Calendar.MINUTE)
        val index = data?.days?.indexOfFirst { it.date == todayKey } ?: -1
        var nextBoundary = 1440 // tengah malam: hari berganti

        views.setViewVisibility(R.id.grou_widget_progress, View.GONE)
        views.setTextViewText(R.id.grou_widget_count, "")

        if (data == null || index < 0) {
            views.setTextViewText(R.id.grou_widget_label, "GROU")
            views.setTextViewText(R.id.grou_widget_title, "Buka GroU")
            views.setTextViewText(R.id.grou_widget_time, "untuk memuat jadwal")
        } else if (data.locked) {
            // Seluruh aplikasi dikunci: isi jadwal tidak ditampilkan.
            views.setTextViewText(R.id.grou_widget_label, "GROU")
            views.setTextViewText(R.id.grou_widget_title, "Terkunci")
            views.setTextViewText(R.id.grou_widget_time, "Buka GroU untuk melihat jadwal")
        } else {
            val today = data.days[index]
            if (today.off) {
                views.setTextViewText(R.id.grou_widget_label, "HARI INI")
                views.setTextViewText(R.id.grou_widget_title, if (today.note != null) "Libur · ${today.note}" else "Hari ini libur")
                views.setTextViewText(R.id.grou_widget_time, "Selamat beristirahat")
            } else {
                val total = today.acts.size
                val done = today.acts.count { it.status == "done" || it.status == "late" }
                if (total > 0) {
                    views.setTextViewText(R.id.grou_widget_count, "$done/$total")
                    views.setViewVisibility(R.id.grou_widget_progress, View.VISIBLE)
                    views.setProgressBar(R.id.grou_widget_progress, total, done, false)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                        views.setColorStateList(R.id.grou_widget_progress, "setProgressTintList", ColorStateList.valueOf(accent))
                        views.setColorStateList(R.id.grou_widget_progress, "setProgressBackgroundTintList", ColorStateList.valueOf(alpha(fg, 0.25f)))
                    }
                }
                for (a in today.acts) {
                    if (a.start > now && a.start < nextBoundary) nextBoundary = a.start
                    if (a.end > now && a.end < nextBoundary) nextBoundary = a.end
                }
                val running = today.acts.firstOrNull { isRunning(it, now) && it.status == null }
                val next = today.acts.filter { it.start > now }.minByOrNull { it.start }
                when {
                    running != null -> {
                        views.setTextViewText(R.id.grou_widget_label, "SEKARANG")
                        views.setTextViewText(R.id.grou_widget_title, running.title)
                        views.setTextViewText(R.id.grou_widget_time, "${hhmm(running.start)}–${hhmm(running.end)}")
                    }
                    next != null -> {
                        val wait = next.start - now
                        val inLabel = if (wait < 60) "$wait mnt lagi" else "${wait / 60} jam ${if (wait % 60 > 0) "${wait % 60} mnt " else ""}lagi"
                        views.setTextViewText(R.id.grou_widget_label, "BERIKUTNYA")
                        views.setTextViewText(R.id.grou_widget_title, next.title)
                        views.setTextViewText(R.id.grou_widget_time, "${hhmm(next.start)} · $inLabel")
                    }
                    else -> {
                        // Hari ini sudah habis: kegiatan pertama di hari kerja berikutnya.
                        var shown = false
                        for (i in index + 1 until data.days.size) {
                            val d = data.days[i]
                            if (d.off || d.acts.isEmpty()) continue
                            val first = d.acts.minByOrNull { it.start }!!
                            val dayLabel = if (i == index + 1) "BESOK" else {
                                val c = Calendar.getInstance(TimeZone.getTimeZone("UTC"))
                                c.timeInMillis = cal.timeInMillis + (i - index) * 86_400_000L
                                weekdays[c.get(Calendar.DAY_OF_WEEK) - 1].uppercase(Locale.ROOT)
                            }
                            views.setTextViewText(R.id.grou_widget_label, dayLabel)
                            views.setTextViewText(R.id.grou_widget_title, first.title)
                            views.setTextViewText(R.id.grou_widget_time, "Mulai ${hhmm(first.start)}")
                            shown = true
                            break
                        }
                        if (!shown) {
                            views.setTextViewText(R.id.grou_widget_label, "HARI INI")
                            views.setTextViewText(R.id.grou_widget_title, if (total == 0) "Tidak ada kegiatan" else "Selesai untuk hari ini")
                            views.setTextViewText(R.id.grou_widget_time, "Buka GroU untuk jadwal berikutnya")
                        }
                    }
                }
            }
        }
        for (id in ids) manager.updateAppWidget(id, views)

        // Segarkan lagi sekitar batas kegiatan berikutnya (atau tengah malam).
        val seconds = cal.get(Calendar.SECOND)
        val delayMs = (nextBoundary - now) * 60_000L - seconds * 1000L + 5_000L
        scheduleRefresh(context, System.currentTimeMillis() + delayMs.coerceAtLeast(60_000L))
    }

    fun renderExpense(context: Context, manager: AppWidgetManager, ids: IntArray) {
        if (ids.isEmpty()) return
        val data = load(context)
        val views = RemoteViews(context.packageName, R.layout.grou_widget_expense)
        val bg = data?.bg ?: DEFAULT_BG
        val fg = data?.fg ?: DEFAULT_FG
        views.setInt(R.id.grou_widget_expense_bg, "setColorFilter", bg)
        views.setInt(R.id.grou_widget_expense_circle, "setColorFilter", data?.accent ?: DEFAULT_ACCENT)
        views.setInt(R.id.grou_widget_expense_icon, "setColorFilter", data?.onAccent ?: DEFAULT_BG)
        views.setTextColor(R.id.grou_widget_expense_title, fg)
        views.setTextColor(R.id.grou_widget_expense_sub, alpha(fg, 0.62f))
        openApp(context, "quick_expense", REQUEST_EXPENSE)?.let { views.setOnClickPendingIntent(R.id.grou_widget_expense_root, it) }
        for (id in ids) manager.updateAppWidget(id, views)
    }

    private fun refreshIntent(context: Context): PendingIntent {
        val intent = Intent(context, TodayWidgetProvider::class.java).setAction(ACTION_REFRESH)
        return PendingIntent.getBroadcast(context, REQUEST_ALARM, intent, immutableFlags())
    }

    private fun scheduleRefresh(context: Context, atMillis: Long) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        // Inexact: cukup untuk widget dan tidak butuh izin alarm presis.
        alarms.set(AlarmManager.RTC, atMillis, refreshIntent(context))
    }

    fun cancelRefresh(context: Context) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        alarms.cancel(refreshIntent(context))
    }
}
