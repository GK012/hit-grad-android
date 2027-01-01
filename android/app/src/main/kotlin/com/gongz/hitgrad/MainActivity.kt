package com.gongz.hitgrad

import android.Manifest
import android.content.ContentUris
import android.content.ContentValues
import android.content.pm.PackageManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.CalendarContract
import android.webkit.CookieManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import org.json.JSONArray
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private val channelName = "hitgrad/native"
    private var pendingCalendarResult: MethodChannel.Result? = null
    private var pendingEventsJson: String = "[]"
    private var pendingTimetableId: String = ""
    private val mainHandler = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getCookies" -> {
                        val url = call.argument<String>("url") ?: ""
                        try {
                            val cm = CookieManager.getInstance()
                            cm.flush()
                            result.success(cm.getCookie(url) ?: "")
                        } catch (e: Exception) {
                            result.success("")
                        }
                    }
                    "setCookie" -> {
                        val url = call.argument<String>("url") ?: ""
                        val cookie = call.argument<String>("cookie") ?: ""
                        try {
                            val cm = CookieManager.getInstance()
                            cm.setAcceptCookie(true)
                            cm.setCookie(url, cookie)
                            cm.flush()
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "clearAllCookies" -> {
                        try {
                            val cm = CookieManager.getInstance()
                            cm.removeAllCookies(null)
                            cm.flush()
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "syncCalendar" -> {
                        val events = call.argument<String>("events") ?: "[]"
                        val timetableId = call.argument<String>("timetableId") ?: ""
                        syncCalendar(events, timetableId, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasCalendarPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) return true
        return checkSelfPermission(Manifest.permission.READ_CALENDAR) == PackageManager.PERMISSION_GRANTED &&
            checkSelfPermission(Manifest.permission.WRITE_CALENDAR) == PackageManager.PERMISSION_GRANTED
    }

    private fun syncCalendar(eventsJson: String, timetableId: String, result: MethodChannel.Result) {
        if (!hasCalendarPermission()) {
            pendingCalendarResult?.success(
                mapOf("success" to false, "created" to 0, "message" to "日历权限请求已取消")
            )
            pendingCalendarResult = result
            pendingEventsJson = eventsJson
            pendingTimetableId = timetableId
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                requestPermissions(
                    arrayOf(
                        Manifest.permission.READ_CALENDAR,
                        Manifest.permission.WRITE_CALENDAR
                    ),
                    4201
                )
            } else {
                pendingCalendarResult = null
                result.success(mapOf("success" to false, "created" to 0, "message" to "未授予系统日历读写权限"))
            }
            return
        }
        doSyncCalendar(eventsJson, timetableId, result)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != 4201) return
        val result = pendingCalendarResult ?: return
        pendingCalendarResult = null
        val granted = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
        if (!granted) {
            result.success(mapOf("success" to false, "created" to 0, "message" to "未授予系统日历读写权限"))
            return
        }
        doSyncCalendar(pendingEventsJson, pendingTimetableId, result)
    }

    private fun doSyncCalendar(eventsJson: String, timetableId: String, result: MethodChannel.Result) {
        Thread {
            try {
                val events = JSONArray(eventsJson)
                val resolver = contentResolver
                var calendarId = findWritableCalendar()
                if (calendarId < 0) {
                    calendarId = createLocalCalendar()
                }
                if (calendarId < 0) {
                    mainHandler.post {
                        result.success(
                            mapOf(
                                "success" to false,
                                "created" to 0,
                                "message" to "未找到可写入的系统日历账户，请先在系统日历中添加本地日历"
                            )
                        )
                    }
                    return@Thread
                }

                val tag = "[工大研助手] $timetableId"
                try {
                    resolver.delete(
                        CalendarContract.Events.CONTENT_URI,
                        "${CalendarContract.Events.DESCRIPTION} LIKE ?",
                        arrayOf("%$tag%")
                    )
                } catch (_: Exception) {
                }

                var created = 0
                for (i in 0 until events.length()) {
                    val row = events.optJSONObject(i) ?: continue
                    val title = row.optString("title", "日程")
                    val startMs = if (row.has("startMs")) row.optLong("startMs", 0L) else row.optLong("startTime", 0L)
                    val endMs = if (row.has("endMs")) row.optLong("endMs", 0L) else row.optLong("endTime", 0L)
                    if (startMs <= 0L || endMs <= startMs) continue
                    val rawDesc = row.optString("description", "")
                    val desc = if (rawDesc.contains(tag)) rawDesc else if (rawDesc.isNotEmpty()) "$rawDesc\n$tag" else tag
                    val values = ContentValues().apply {
                        put(CalendarContract.Events.DTSTART, startMs)
                        put(CalendarContract.Events.DTEND, endMs)
                        put(CalendarContract.Events.TITLE, title)
                        put(CalendarContract.Events.DESCRIPTION, desc)
                        put(CalendarContract.Events.EVENT_LOCATION, row.optString("location", ""))
                        put(CalendarContract.Events.CALENDAR_ID, calendarId)
                        put(CalendarContract.Events.EVENT_TIMEZONE, TimeZone.getDefault().id)
                    }
                    val uri = resolver.insert(CalendarContract.Events.CONTENT_URI, values)
                    if (uri != null) {
                        val eventId = ContentUris.parseId(uri)
                        try {
                            val reminder = ContentValues().apply {
                                put(CalendarContract.Reminders.EVENT_ID, eventId)
                                put(
                                    CalendarContract.Reminders.MINUTES,
                                    row.optInt("reminderMinutes", 15)
                                )
                                put(
                                    CalendarContract.Reminders.METHOD,
                                    CalendarContract.Reminders.METHOD_ALERT
                                )
                            }
                            resolver.insert(CalendarContract.Reminders.CONTENT_URI, reminder)
                        } catch (_: Exception) {
                        }
                        created++
                    }
                }
                mainHandler.post {
                    result.success(
                        if (created > 0) {
                            mapOf(
                                "success" to true,
                                "created" to created,
                                "message" to "已同步 $created 条日程到手机日历（提前提醒已配置）"
                            )
                        } else {
                            mapOf("success" to false, "created" to 0, "message" to "没有可写入的日程")
                        }
                    )
                }
            } catch (e: Exception) {
                mainHandler.post {
                    result.success(
                        mapOf(
                            "success" to false,
                            "created" to 0,
                            "message" to "日历同步失败：${e.message ?: "未知错误"}"
                        )
                    )
                }
            }
        }.start()
    }

    private fun findWritableCalendar(): Long {
        val resolver = contentResolver
        val projection = arrayOf(
            CalendarContract.Calendars._ID,
            CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
            CalendarContract.Calendars.VISIBLE
        )
        try {
            resolver.query(
                CalendarContract.Calendars.CONTENT_URI,
                projection,
                null,
                null,
                null
            )?.use { cursor ->
                while (cursor.moveToNext()) {
                    val id = cursor.getLong(0)
                    val access = cursor.getInt(1)
                    val visible = cursor.getInt(2)
                    if (visible == 1 && access >= CalendarContract.Calendars.CAL_ACCESS_CONTRIBUTOR) {
                        return id
                    }
                }
            }
        } catch (_: Exception) {
        }
        return -1L
    }

    private fun createLocalCalendar(): Long {
        return try {
            val accountName = "工大研助手"
            val values = ContentValues().apply {
                put(CalendarContract.Calendars.ACCOUNT_NAME, accountName)
                put(CalendarContract.Calendars.ACCOUNT_TYPE, CalendarContract.ACCOUNT_TYPE_LOCAL)
                put(CalendarContract.Calendars.NAME, accountName)
                put(CalendarContract.Calendars.CALENDAR_DISPLAY_NAME, accountName)
                put(CalendarContract.Calendars.CALENDAR_COLOR, 0xFF0A4DA2.toInt())
                put(
                    CalendarContract.Calendars.CALENDAR_ACCESS_LEVEL,
                    CalendarContract.Calendars.CAL_ACCESS_OWNER
                )
                put(CalendarContract.Calendars.OWNER_ACCOUNT, accountName)
                put(CalendarContract.Calendars.VISIBLE, 1)
                put(CalendarContract.Calendars.SYNC_EVENTS, 1)
                put(CalendarContract.Calendars.CALENDAR_TIME_ZONE, TimeZone.getDefault().id)
            }
            val uri = CalendarContract.Calendars.CONTENT_URI.buildUpon()
                .appendQueryParameter(CalendarContract.CALLER_IS_SYNCADAPTER, "true")
                .appendQueryParameter(CalendarContract.Calendars.ACCOUNT_NAME, accountName)
                .appendQueryParameter(
                    CalendarContract.Calendars.ACCOUNT_TYPE,
                    CalendarContract.ACCOUNT_TYPE_LOCAL
                )
                .build()
            val created = contentResolver.insert(uri, values)
            if (created != null) ContentUris.parseId(created) else -1L
        } catch (_: Exception) {
            -1L
        }
    }
}
