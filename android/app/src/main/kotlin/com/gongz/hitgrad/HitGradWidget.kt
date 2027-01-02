package com.gongz.hitgrad

import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import org.json.JSONObject

object WidgetSnapshotStore {
    private const val PREFS = "hitgrad_widget_prefs"
    private const val KEY_JSON = "snapshot_json"
    private const val KEY_LIVE_ENABLED = "live_enabled"

    fun saveSnapshot(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_JSON, json)
            .apply()
    }

    fun readSnapshot(context: Context): JSONObject {
        val raw = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getString(KEY_JSON, "") ?: ""
        return try {
            if (raw.isNotEmpty()) JSONObject(raw) else JSONObject()
        } catch (_: Exception) {
            JSONObject()
        }
    }

    fun setLiveEnabled(context: Context, enabled: Boolean) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .edit()
            .putBoolean(KEY_LIVE_ENABLED, enabled)
            .apply()
    }

    fun isLiveEnabled(context: Context): Boolean =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            .getBoolean(KEY_LIVE_ENABLED, false)

    fun refreshAllWidgets(context: Context) {
        try {
            val mgr = AppWidgetManager.getInstance(context)
            val cn = ComponentName(context, TodayCourseWidgetProvider::class.java)
            val ids = mgr.getAppWidgetIds(cn)
            if (ids != null && ids.isNotEmpty()) {
                for (id in ids) {
                    TodayCourseWidgetProvider.updateSingleWidget(context, mgr, id)
                }
            }
        } catch (_: Exception) {
        }
    }
}

class TodayCourseWidgetProvider : AppWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray) {
        for (appWidgetId in appWidgetIds) {
            updateSingleWidget(context, appWidgetManager, appWidgetId)
        }
    }

    companion object {
        fun updateSingleWidget(context: Context, mgr: AppWidgetManager, widgetId: Int) {
            val snap = WidgetSnapshotStore.readSnapshot(context)
            val views = RemoteViews(context.packageName, R.layout.widget_hit_grad)

            val dateLabel = snap.optString("dateLabel", "工大研助手")
            val weekNum = snap.optInt("weekNumber", 0)
            val weekText = if (weekNum > 0) "$dateLabel · 第${weekNum}周" else "$dateLabel · 哈工大本部"
            val nextStatus = snap.optString("nextStatus", "idle")
            val badgeText = when (nextStatus) {
                "ongoing" -> "上课中"
                "upcoming" -> "下一节"
                "ddl" -> "临近DDL"
                else -> "今日"
            }
            val headline = snap.optString("headline", "点击导入研究生课表")
            val subline = snap.optString("subline", "今日课程 · 雨课堂 DDL · 校园卡一瞥")
            val alertText = snap.optString("alertText", "")
            val cardBalance = snap.optString("cardBalance", "")
            val pendingTasks = snap.optInt("pendingTasks", 0)

            views.setTextViewText(R.id.widget_badge, badgeText)
            views.setTextViewText(R.id.widget_meta, weekText)
            views.setTextViewText(R.id.widget_headline, headline)
            views.setTextViewText(R.id.widget_subline, subline)

            if (cardBalance.isNotEmpty()) {
                views.setTextViewText(R.id.widget_card_balance, "卡 ¥$cardBalance")
                views.setViewVisibility(R.id.widget_card_balance, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_card_balance, View.GONE)
            }

            if (alertText.isNotEmpty()) {
                views.setTextViewText(R.id.widget_alert, alertText)
                views.setViewVisibility(R.id.widget_alert, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_alert, View.GONE)
            }

            val ddls = snap.optJSONArray("ddls")
            val courses = snap.optJSONArray("todayCourses")
            var extraLine = ""
            if (ddls != null && ddls.length() > 0) {
                val d0 = ddls.optJSONObject(0)
                if (d0 != null) {
                    val days = d0.optInt("daysLeft", 0)
                    val dStr = if (days <= 0) "今天" else "${days}天"
                    extraLine = "[${d0.optString("badge")}] ${d0.optString("title")} · $dStr"
                }
            } else if (courses != null && courses.length() > 1) {
                val c1 = courses.optJSONObject(1)
                if (c1 != null) {
                    extraLine = "后续：${c1.optString("time")} ${c1.optString("name")}"
                }
            }
            if (extraLine.isNotEmpty()) {
                views.setTextViewText(R.id.widget_extra, extraLine)
                views.setViewVisibility(R.id.widget_extra, View.VISIBLE)
            } else {
                views.setViewVisibility(R.id.widget_extra, View.GONE)
            }

            val footerText = if (pendingTasks > 0) "待办 $pendingTasks 项 · 点此查看" else "点击打开工大研助手"
            views.setTextViewText(R.id.widget_footer, footerText)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("target_tab", 0)
            }
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val pi = PendingIntent.getActivity(context, 4210, launchIntent, piFlags)
            views.setOnClickPendingIntent(R.id.widget_root, pi)

            mgr.updateAppWidget(widgetId, views)
        }
    }
}

object LiveClassNotificationManager {
    private const val CHANNEL_ID = "hitgrad_live_class"
    private const val NOTIF_ID = 4208

    fun ensureChannel(context: Context) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            val ch = NotificationChannel(
                CHANNEL_ID,
                "实时课程与 DDL 看板",
                NotificationManager.IMPORTANCE_LOW
            ).apply {
                description = "在通知栏与锁屏展示当前/下一节课倒计时及临近 DDL（无声音打扰）"
                setShowBadge(false)
            }
            nm.createNotificationChannel(ch)
        }
    }

    fun update(context: Context) {
        if (!WidgetSnapshotStore.isLiveEnabled(context)) {
            dismiss(context)
            return
        }
        try {
            ensureChannel(context)
            val snap = WidgetSnapshotStore.readSnapshot(context)
            val headline = snap.optString("headline", "工大研助手")
            val subline = snap.optString("subline", "打开查看今日课表与 DDL")
            val nextStatus = snap.optString("nextStatus", "idle")
            val alertText = snap.optString("alertText", "")
            val nextStartMs = snap.optLong("nextStartMs", 0L)
            val nextEndMs = snap.optLong("nextEndMs", 0L)

            val title = when (nextStatus) {
                "ongoing" -> "正在上课 · $headline"
                "upcoming" -> "即将上课 · $headline"
                "ddl" -> "临近截止 · $headline"
                else -> "工大研今日 · $headline"
            }
            val body = if (alertText.isNotEmpty()) "$subline\n$alertText" else subline

            val openIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
                putExtra("target_tab", 0)
            }
            val piFlags = PendingIntent.FLAG_UPDATE_CURRENT or
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) PendingIntent.FLAG_IMMUTABLE else 0
            val pi = PendingIntent.getActivity(context, 4211, openIntent, piFlags)

            val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                android.app.Notification.Builder(context, CHANNEL_ID)
            } else {
                @Suppress("DEPRECATION")
                android.app.Notification.Builder(context)
            }
            builder.setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(android.app.Notification.BigTextStyle().bigText(body))
                .setOngoing(true)
                .setOnlyAlertOnce(true)
                .setContentIntent(pi)

            val now = System.currentTimeMillis()
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
                if (nextStatus == "ongoing" && nextEndMs > now) {
                    builder.setWhen(nextEndMs).setUsesChronometer(true).setChronometerCountDown(true)
                } else if (nextStatus == "upcoming" && nextStartMs > now) {
                    builder.setWhen(nextStartMs).setUsesChronometer(true).setChronometerCountDown(true)
                }
            }

            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.notify(NOTIF_ID, builder.build())
        } catch (_: Exception) {
        }
    }

    fun dismiss(context: Context) {
        try {
            val nm = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            nm.cancel(NOTIF_ID)
        } catch (_: Exception) {
        }
    }
}
