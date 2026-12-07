import CoreTelephony
import Flutter
import UIKit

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
    let channel = FlutterMethodChannel(
      name: "sketchmate/region",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { call, result in
      if call.method != "hints" {
        result(FlutterMethodNotImplemented)
        return
      }
      var sim = ""
      let info = CTTelephonyNetworkInfo()
      if let providers = info.serviceSubscriberCellularProviders {
        for carrier in providers.values {
          let iso = (carrier.isoCountryCode ?? "").uppercased()
          if iso.count == 2 {
            sim = iso
            break
          }
        }
      }
      result([
        "timezone": TimeZone.current.identifier,
        "sim": sim,
        "network": sim,
      ])
    }
  }
}
