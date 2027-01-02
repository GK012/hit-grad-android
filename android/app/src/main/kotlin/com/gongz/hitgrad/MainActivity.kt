package com.gongz.hitgrad

import android.Manifest
import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.ContentUris
import android.content.ContentValues
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.CalendarContract
import android.webkit.CookieManager
import android.webkit.WebResourceRequest
import android.webkit.WebView
import android.webkit.WebViewClient
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi
import org.json.JSONArray
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private val channelName = "hitgrad/native"
    private var pendingCalendarResult: MethodChannel.Result? = null
    private var pendingNotifResult: MethodChannel.Result? = null
    private var pendingEventsJson: String = "[]"
    private var pendingTimetableId: String = ""
    private val mainHandler = Handler(Looper.getMainLooper())
    private var lastExternalUri: String = ""
    private var lastExternalMs: Long = 0L

    private fun isNonHttpScheme(url: String): Boolean {
        val t = url.trim()
        if (t.isEmpty()) return false
        val l = t.lowercase()
        if (l.startsWith("http://") || l.startsWith("https://") ||
            l.startsWith("about:") || l.startsWith("data:") ||
            l.startsWith("blob:") || l.startsWith("javascript:")
        ) return false
        return Regex("^[a-zA-Z][a-zA-Z0-9+.-]*:").containsMatchIn(t)
    }

    /** 完整处理 Android 支付与系统外链：支持 intent:// 解析（含 browser_fallback_url）及 alipays://、weixin://、upwrp:// 等 */
    private fun launchExternalUriInternal(rawUrl: String): Map<String, Any> {
        val trimmed = rawUrl.trim()
        val now = System.currentTimeMillis()
        if (trimmed == lastExternalUri && now - lastExternalMs < 1500L) {
            return mapOf("launched" to true, "fallbackUrl" to "")
        }
        lastExternalUri = trimmed
        lastExternalMs = now

        if (trimmed.lowercase().startsWith("intent://")) {
            try {
                val intent = Intent.parseUri(trimmed, Intent.URI_INTENT_SCHEME)
                intent.addCategory(Intent.CATEGORY_BROWSABLE)
                intent.component = null
                intent.selector = null
                intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
                val fallback = intent.getStringExtra("browser_fallback_url") ?: ""
                return try {
                    startActivity(intent)
                    mapOf("launched" to true, "fallbackUrl" to "")
                } catch (_: Exception) {
                    mapOf("launched" to false, "fallbackUrl" to fallback)
                }
            } catch (_: Exception) {
                return mapOf("launched" to false, "fallbackUrl" to "")
            }
        }
        return try {
            val intent = Intent(Intent.ACTION_VIEW, Uri.parse(trimmed)).apply {
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            }
            startActivity(intent)
            mapOf("launched" to true, "fallbackUrl" to "")
        } catch (_: Exception) {
            mapOf("launched" to false, "fallbackUrl" to "")
        }
    }

    /** 增强内置浏览器 WebView：主框架 + iframe 双拦截支付 Scheme，关闭多窗口丢 POST 问题并去掉 "; wv" UA */
    private fun configurePaymentWebView(engine: FlutterEngine, webViewId: Long): Boolean {
        return try {
            val wv = WebViewFlutterAndroidExternalApi.getWebView(engine, webViewId) ?: return false
            mainHandler.post {
                try {
                    wv.settings.setSupportMultipleWindows(false)
                    val ua = wv.settings.userAgentString ?: ""
                    if (ua.contains("; wv")) {
                        wv.settings.userAgentString = ua.replace("; wv", "")
                    }
                    val delegate: WebViewClient? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        wv.webViewClient
                    } else null
                    wv.webViewClient = object : WebViewClient() {
                        override fun shouldOverrideUrlLoading(view: WebView?, request: WebResourceRequest?): Boolean {
                            val u = request?.url?.toString() ?: ""
                            if (isNonHttpScheme(u)) {
                                val r = launchExternalUriInternal(u)
                                val fb = (r["fallbackUrl"] as? String) ?: ""
                                if (r["launched"] != true && (fb.startsWith("http://") || fb.startsWith("https://"))) {
                                    view?.loadUrl(fb)
                                }
                                return true
                            }
                            return delegate?.shouldOverrideUrlLoading(view, request) ?: false
                        }

                        @Suppress("DEPRECATION")
                        override fun shouldOverrideUrlLoading(view: WebView?, url: String?): Boolean {
                            val u = url ?: ""
                            if (isNonHttpScheme(u)) {
                                val r = launchExternalUriInternal(u)
                                val fb = (r["fallbackUrl"] as? String) ?: ""
                                if (r["launched"] != true && (fb.startsWith("http://") || fb.startsWith("https://"))) {
                                    view?.loadUrl(fb)
                                }
                                return true
                            }
                            return delegate?.shouldOverrideUrlLoading(view, url) ?: false
                        }

                        override fun onPageStarted(view: WebView?, url: String?, favicon: android.graphics.Bitmap?) {
                            delegate?.onPageStarted(view, url, favicon)
                        }

                        override fun onPageFinished(view: WebView?, url: String?) {
                            delegate?.onPageFinished(view, url)
                        }

                        override fun onReceivedError(
                            view: WebView?,
                            request: WebResourceRequest?,
                            error: android.webkit.WebResourceError?
                        ) {
                            delegate?.onReceivedError(view, request, error)
                        }
                    }
                } catch (_: Exception) {
                }
            }
            true
        } catch (_: Exception) {
            false
        }
    }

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
                    "openExternalUri" -> {
                        val url = call.argument<String>("url") ?: ""
                        result.success(launchExternalUriInternal(url))
                    }
                    "configurePaymentWebView" -> {
                        val idNum = call.argument<Number>("webViewId")?.toLong() ?: -1L
                        result.success(if (idNum >= 0) configurePaymentWebView(flutterEngine, idNum) else false)
                    }
                    "syncWidgetSnapshot" -> {
                        val json = call.argument<String>("json") ?: "{}"
                        WidgetSnapshotStore.saveSnapshot(this, json)
                        WidgetSnapshotStore.refreshAllWidgets(this)
                        LiveClassNotificationManager.update(this)
                        result.success(true)
                    }
                    "pinHomeWidget" -> {
                        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                            val mgr = AppWidgetManager.getInstance(this)
                            val provider = ComponentName(this, TodayCourseWidgetProvider::class.java)
                            if (mgr.isRequestPinAppWidgetSupported) {
                                mgr.requestPinAppWidget(provider, null, null)
                                result.success(true)
                            } else {
                                result.success(false)
                            }
                        } else {
                            result.success(false)
                        }
                    }
                    "setLiveNotification" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        if (!enabled) {
                            WidgetSnapshotStore.setLiveEnabled(this, false)
                            LiveClassNotificationManager.dismiss(this)
                            result.success(true)
                        } else if (Build.VERSION.SDK_INT >= 33 &&
                            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
                        ) {
                            pendingNotifResult = result
                            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4202)
                        } else {
                            WidgetSnapshotStore.setLiveEnabled(this, true)
                            LiveClassNotificationManager.update(this)
                            result.success(true)
                        }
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
        if (requestCode == 4202) {
            val res = pendingNotifResult ?: return
            pendingNotifResult = null
            val ok = grantResults.isNotEmpty() && grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            WidgetSnapshotStore.setLiveEnabled(this, ok)
            if (ok) LiveClassNotificationManager.update(this) else LiveClassNotificationManager.dismiss(this)
            res.success(ok)
            return
        }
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
