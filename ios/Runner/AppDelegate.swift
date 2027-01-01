import Flutter
import GoogleMaps
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  /// Apple ka aakhri jawab (Dart "vb/push" se poochti hai)
  static var apnsStatus = "Apple se abhi koi jawab nahi"
  var pushChannel: FlutterMethodChannel?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // Google Maps key: Info.plist > GMSApiKey
    if let key = Bundle.main.object(forInfoDictionaryKey: "GMSApiKey") as? String, !key.isEmpty {
      GMSServices.provideAPIKey(key)
    }
    // Notification aaya / dabaya: iPhone yeh khabar Flutter ko de (wahan se firebase_messaging
    // aur flutter_local_notifications tak). Iske bina tap par call screen nahi khulti thi.
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    // Dart Firebase shuru karke yahan bolti hai: ab Apple se token maango
    if let reg = engineBridge.pluginRegistry.registrar(forPlugin: "VBPush") {
      let ch = FlutterMethodChannel(name: "vb/push", binaryMessenger: reg.messenger())
      ch.setMethodCallHandler { call, result in
        switch call.method {
        case "register":
          DispatchQueue.main.async { UIApplication.shared.registerForRemoteNotifications() }
          result(true)
        case "status":
          result(AppDelegate.apnsStatus)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
      pushChannel = ch
    }
    // Plugins ab jude: delegate dobara pakka kar do (koi plugin ise badal na de)
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
  }

  override func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
    AppDelegate.apnsStatus = "token mil gaya (\(deviceToken.count) bytes)"
    NSLog("VB APNs: %@", AppDelegate.apnsStatus)
    super.application(application, didRegisterForRemoteNotificationsWithDeviceToken: deviceToken)
  }

  override func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
    AppDelegate.apnsStatus = "token nahi mila: \(error.localizedDescription)"
    NSLog("VB APNs: %@", AppDelegate.apnsStatus)
    super.application(application, didFailToRegisterForRemoteNotificationsWithError: error)
  }
}
