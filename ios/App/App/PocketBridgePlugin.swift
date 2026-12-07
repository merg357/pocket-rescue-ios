import Foundation
import UIKit
import WebKit
import Capacitor
import UserNotifications

/// PocketBridge — iOS counterpart of the Android shell's native surface for
/// Pocket Rescue (BillingBridge + Android alarm/notification calls in
/// MainActivity.java). A document-start user script (installed in `load()`)
/// defines `window.BillingBridge` and `window.Android` with the exact
/// JS-facing names/signatures the shipped web core already calls, so the
/// core runs unchanged apart from the approved iOS cuts (promo-code entry
/// removed; store wording).
///
/// Synchronous-return methods on Android (BillingBridge.getState,
/// Android.notifStatus) cannot be synchronous through the Capacitor promise
/// bridge, so the shim serves them from JS-side caches that native seeds at
/// document start and refreshes on every state change — the same mirror
/// pattern as the Vialera/HeartFund ports.
@objc(PocketBridgePlugin)
public class PocketBridgePlugin: CAPPlugin, CAPBridgedPlugin,
    UNUserNotificationCenterDelegate {

    public let identifier = "PocketBridgePlugin"
    public let jsName = "PocketBridge"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "billingBuy", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRestore", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "billingRefresh", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "scheduleAlarm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "cancelAlarm", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "requestNotifs", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "syncNotifStatus", returnType: CAPPluginReturnPromise)
    ]

    // MARK: - JS shim (document start)

    private static let shimJS = #"""
(function(){
  if (window.BillingBridge) return;
  function plugin(){ return window.Capacitor && window.Capacitor.Plugins && window.Capacitor.Plugins.PocketBridge; }
  function callNative(name, opts){ var p = plugin(); if (p && p[name]) { try { var r = p[name](opts || {}); if (r && r.catch) r.catch(function(){}); } catch(e){} } }
  window.__prBillingState = '';
  window.__prNotifStatus = '';
  window.BillingBridge = {
    getState: function(){ callNative('billingRefresh', {}); return window.__prBillingState || '{"owned":false,"status":"connecting","price":"","debug":""}'; },
    buy: function(){ callNative('billingBuy', {}); },
    restore: function(){ callNative('billingRestore', {}); }
  };
  window.Android = {
    scheduleAlarm: function(id, delayMs, title, body){ callNative('scheduleAlarm', {id: id, delayMs: delayMs, title: title || '', body: body || ''}); },
    cancelAlarm: function(id){ callNative('cancelAlarm', {id: id}); },
    notifStatus: function(){ callNative('syncNotifStatus', {}); return window.__prNotifStatus || 'unknown'; },
    requestNotifs: function(){ callNative('requestNotifs', {}); },
    setSubScreen: function(sub){ window.__prSubScreen = sub; }
  };
})();
"""#

    // MARK: - State

    private let store = StoreKitManager()

    override public func load() {
        if let webView = bridge?.webView {
            let ucs = webView.configuration.userContentController
            ucs.addUserScript(WKUserScript(source: PocketBridgePlugin.shimJS,
                                           injectionTime: .atDocumentStart, forMainFrameOnly: true))
        }
        UNUserNotificationCenter.current().delegate = self

        store.onState = { [weak self] json in self?.pushBilling(json) }
        store.onToast = { [weak self] msg in self?.toast(msg) }
        store.refresh()
        refreshNotifCache()

        NotificationCenter.default.addObserver(self, selector: #selector(appDidBecomeActive),
                                               name: UIApplication.didBecomeActiveNotification, object: nil)
        // Mirror Android's onPageFinished billing push (plus a later repeat):
        // if StoreKit answered before the page defined __onBilling, the push
        // is a no-op and these retries deliver the state.
        for delay in [2.0, 5.0] {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                guard let self else { return }
                self.pushBilling(self.store.stateJSON())
                self.refreshNotifCache()
            }
        }
    }

    @objc private func appDidBecomeActive() {
        store.refresh()
        refreshNotifCache()
        eval("window.__onNativeResume&&window.__onNativeResume()")
    }

    // MARK: - Pushes into the page

    private func eval(_ js: String) {
        DispatchQueue.main.async { [weak self] in
            self?.bridge?.webView?.evaluateJavaScript(js, completionHandler: nil)
        }
    }

    private func jsStringLiteral(_ s: String) -> String {
        guard let data = try? JSONSerialization.data(withJSONObject: [s]),
              let arr = String(data: data, encoding: .utf8),
              arr.count >= 2 else { return "\"\"" }
        return String(arr.dropFirst().dropLast())
    }

    private func pushBilling(_ json: String) {
        eval("window.__prBillingState=\(jsStringLiteral(json));window.__onBilling&&window.__onBilling(\(json))")
    }

    private func pushNotifStatus(_ status: String) {
        eval("window.__prNotifStatus=\(jsStringLiteral(status))")
    }

    private func toast(_ msg: String) {
        eval("window.toast&&window.toast(\(jsStringLiteral(msg)))")
    }

    private func refreshNotifCache() {
        UNUserNotificationCenter.current().getNotificationSettings { [weak self] settings in
            let s: String
            switch settings.authorizationStatus {
            case .authorized, .provisional, .ephemeral: s = "granted"
            case .denied: s = "denied"
            default: s = "notDetermined"
            }
            self?.pushNotifStatus(s)
        }
    }

    // MARK: - Plugin methods (JS -> native)

    @objc func billingBuy(_ call: CAPPluginCall) {
        store.buy()
        call.resolve()
    }

    @objc func billingRestore(_ call: CAPPluginCall) {
        store.restore()
        call.resolve()
    }

    @objc func billingRefresh(_ call: CAPPluginCall) {
        store.refresh()
        call.resolve()
    }

    @objc func scheduleAlarm(_ call: CAPPluginCall) {
        let id = call.getInt("id") ?? 0
        let delayMs = call.getDouble("delayMs") ?? 0
        let content = UNMutableNotificationContent()
        content.title = call.getString("title") ?? "Pocket Rescue"
        content.body = call.getString("body") ?? ""
        content.sound = .default
        let seconds = max(delayMs / 1000.0, 1.0)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(identifier: "certalarm-\(id)", content: content, trigger: trigger)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
        call.resolve()
    }

    @objc func cancelAlarm(_ call: CAPPluginCall) {
        let id = call.getInt("id") ?? 0
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: ["certalarm-\(id)"])
        call.resolve()
    }

    @objc func requestNotifs(_ call: CAPPluginCall) {
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] _, _ in
            self?.refreshNotifCache()
        }
        call.resolve()
    }

    @objc func syncNotifStatus(_ call: CAPPluginCall) {
        refreshNotifCache()
        call.resolve()
    }

    // MARK: - UNUserNotificationCenterDelegate

    public func userNotificationCenter(_ center: UNUserNotificationCenter,
                                       willPresent notification: UNNotification,
                                       withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound])
    }
}
