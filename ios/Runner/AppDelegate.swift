import EventKit
import Flutter
import UIKit
import WebKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "HitGradNativePlugin") {
      HitGradNativePlugin.register(with: registrar)
    }
  }
}

final class HitGradNativePlugin: NSObject, FlutterPlugin {
  private let eventStore = EKEventStore()

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "hitgrad/native",
      binaryMessenger: registrar.messenger()
    )
    let instance = HitGradNativePlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "getCookies":
      let urlStr = args["url"] as? String ?? ""
      handleGetCookies(urlStr: urlStr, result: result)
    case "setCookie":
      let urlStr = args["url"] as? String ?? ""
      let cookieStr = args["cookie"] as? String ?? ""
      handleSetCookie(urlStr: urlStr, cookieStr: cookieStr, result: result)
    case "clearAllCookies":
      handleClearAllCookies(result: result)
    case "syncCalendar":
      let eventsJson = args["events"] as? String ?? "[]"
      let timetableId = args["timetableId"] as? String ?? ""
      handleSyncCalendar(eventsJson: eventsJson, timetableId: timetableId, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func handleGetCookies(urlStr: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      let store = WKWebsiteDataStore.default().httpCookieStore
      let targetUrl = URL(string: urlStr)
      let targetHost = (targetUrl?.host ?? "").lowercased()
      let targetPath = (targetUrl?.path.isEmpty == false ? targetUrl!.path : "/")

      store.getAllCookies { cookies in
        let now = Date()
        var pairs: [String] = []
        for cookie in cookies {
          if let exp = cookie.expiresDate, exp < now {
            continue
          }
          if !targetHost.isEmpty {
            let domain = cookie.domain.lowercased()
            let cleanDomain = domain.hasPrefix(".") ? String(domain.dropFirst()) : domain
            let hostMatches = targetHost == cleanDomain || targetHost.hasSuffix("." + cleanDomain)
            if !hostMatches { continue }
            if !cookie.path.isEmpty && cookie.path != "/" && !targetPath.hasPrefix(cookie.path) {
              continue
            }
          }
          pairs.append("\(cookie.name)=\(cookie.value)")
        }
        result(pairs.joined(separator: "; "))
      }
    }
  }

  private func handleSetCookie(urlStr: String, cookieStr: String, result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      let trimmed = cookieStr.trimmingCharacters(in: .whitespacesAndNewlines)
      guard !trimmed.isEmpty, let targetUrl = URL(string: urlStr), let host = targetUrl.host else {
        result(false)
        return
      }
      let parts = trimmed.split(separator: ";").map { $0.trimmingCharacters(in: .whitespaces) }
      guard let first = parts.first, let eqIdx = first.firstIndex(of: "=") else {
        result(false)
        return
      }
      let name = String(first[..<eqIdx]).trimmingCharacters(in: .whitespaces)
      let value = String(first[first.index(after: eqIdx)...]).trimmingCharacters(in: .whitespaces)
      guard !name.isEmpty else {
        result(false)
        return
      }
      var domain = host
      var path = "/"
      var isSecure = targetUrl.scheme?.lowercased() == "https"
      for attr in parts.dropFirst() {
        let lower = attr.lowercased()
        if lower.hasPrefix("domain=") {
          domain = String(attr.dropFirst("domain=".count)).trimmingCharacters(in: .whitespaces)
        } else if lower.hasPrefix("path=") {
          path = String(attr.dropFirst("path=".count)).trimmingCharacters(in: .whitespaces)
        } else if lower == "secure" {
          isSecure = true
        }
      }
      var props: [HTTPCookiePropertyKey: Any] = [
        .name: name,
        .value: value,
        .domain: domain,
        .path: path,
      ]
      if isSecure {
        props[.secure] = "TRUE"
      }
      guard let cookie = HTTPCookie(properties: props) else {
        result(false)
        return
      }
      WKWebsiteDataStore.default().httpCookieStore.setCookie(cookie) {
        result(true)
      }
    }
  }

  private func handleClearAllCookies(result: @escaping FlutterResult) {
    DispatchQueue.main.async {
      let dataStore = WKWebsiteDataStore.default()
      dataStore.removeData(
        ofTypes: [WKWebsiteDataTypeCookies, WKWebsiteDataTypeSessionStorage, WKWebsiteDataTypeLocalStorage],
        modifiedSince: Date(timeIntervalSince1970: 0)
      ) {
        result(true)
      }
    }
  }

  private func handleSyncCalendar(
    eventsJson: String,
    timetableId: String,
    result: @escaping FlutterResult
  ) {
    let proceed: (Bool) -> Void = { [weak self] granted in
      guard let self = self else { return }
      if !granted {
        DispatchQueue.main.async {
          result([
            "success": false,
            "created": 0,
            "message": "未授予系统日历访问权限，请在「设置 → 隐私 → 日历」开启权限",
          ])
        }
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        let response = self.writeEventsToCalendar(eventsJson: eventsJson, timetableId: timetableId)
        DispatchQueue.main.async {
          result(response)
        }
      }
    }

    if #available(iOS 17.0, *) {
      eventStore.requestFullAccessToEvents { granted, _ in
        proceed(granted)
      }
    } else {
      eventStore.requestAccess(to: .event) { granted, _ in
        proceed(granted)
      }
    }
  }

  private func writeEventsToCalendar(eventsJson: String, timetableId: String) -> [String: Any] {
    guard let data = eventsJson.data(using: .utf8),
          let rawArray = try? JSONSerialization.jsonObject(with: data) as? [[String: Any]] else {
      return ["success": false, "created": 0, "message": "日历数据解析失败"]
    }
    guard let targetCalendar = eventStore.defaultCalendarForNewEvents
            ?? eventStore.calendars(for: .event).first(where: { $0.allowsContentModifications }) else {
      return ["success": false, "created": 0, "message": "未找到可写入的系统日历账户"]
    }

    let tag = "[工大研助手] \(timetableId)"
    let now = Date()
    let startRange = Calendar.current.date(byAdding: .year, value: -1, to: now) ?? now
    let endRange = Calendar.current.date(byAdding: .year, value: 2, to: now) ?? now
    let predicate = eventStore.predicateForEvents(
      withStart: startRange,
      end: endRange,
      calendars: [targetCalendar]
    )
    for existing in eventStore.events(matching: predicate) {
      if let notes = existing.notes, notes.contains(tag) {
        try? eventStore.remove(existing, span: .thisEvent, commit: false)
      }
    }

    var created = 0
    for row in rawArray {
      let title = (row["title"] as? String) ?? "日程"
      let startMs = (row["startMs"] as? NSNumber)?.int64Value
        ?? (row["startTime"] as? NSNumber)?.int64Value ?? 0
      let endMs = (row["endMs"] as? NSNumber)?.int64Value
        ?? (row["endTime"] as? NSNumber)?.int64Value ?? 0
      if startMs <= 0 || endMs <= startMs { continue }

      let event = EKEvent(eventStore: eventStore)
      event.calendar = targetCalendar
      event.title = title
      event.startDate = Date(timeIntervalSince1970: TimeInterval(startMs) / 1000.0)
      event.endDate = Date(timeIntervalSince1970: TimeInterval(endMs) / 1000.0)
      if let loc = row["location"] as? String, !loc.isEmpty {
        event.location = loc
      }
      let rawDesc = (row["description"] as? String) ?? ""
      if rawDesc.contains(tag) {
        event.notes = rawDesc
      } else if !rawDesc.isEmpty {
        event.notes = "\(rawDesc)\n\(tag)"
      } else {
        event.notes = tag
      }
      let reminderMins = (row["reminderMinutes"] as? NSNumber)?.intValue ?? 15
      if reminderMins > 0 {
        event.addAlarm(EKAlarm(relativeOffset: -TimeInterval(reminderMins * 60)))
      }
      do {
        try eventStore.save(event, span: .thisEvent, commit: false)
        created += 1
      } catch {
        continue
      }
    }

    do {
      try eventStore.commit()
    } catch {
      return ["success": false, "created": 0, "message": "日历写入提交失败：\(error.localizedDescription)"]
    }
    if created > 0 {
      return [
        "success": true,
        "created": created,
        "message": "已同步 \(created) 条日程到 iPhone 系统日历（提前提醒已配置）",
      ]
    }
    return ["success": false, "created": 0, "message": "没有可写入的日程"]
  }
}
