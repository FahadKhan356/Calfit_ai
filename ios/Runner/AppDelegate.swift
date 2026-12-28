import AVFoundation
import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var sfxPlayer: AVAudioPlayer?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "CalfitSfx")
    let channel = FlutterMethodChannel(
      name: "calfit/sfx",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    channel.setMethodCallHandler { [weak self] call, result in
      guard call.method == "playAsset",
            let args = call.arguments as? [String: Any],
            let assetPath = args["asset"] as? String else {
        result(FlutterMethodNotImplemented)
        return
      }
      self?.playAsset(assetPath, registrar: registrar)
      result(true)
    }
  }

  private func playAsset(_ assetPath: String, registrar: FlutterPluginRegistrar?) {
    let key = registrar?.lookupKey(forAsset: assetPath) ?? FlutterDartProject.lookupKey(forAsset: assetPath)
    guard let path = Bundle.main.path(forResource: key, ofType: nil) else { return }
    let url = URL(fileURLWithPath: path)
    do {
      try AVAudioSession.sharedInstance().setCategory(.ambient, options: [.mixWithOthers])
      try AVAudioSession.sharedInstance().setActive(true)
      let player = try AVAudioPlayer(contentsOf: url)
      player.volume = 0.85
      player.prepareToPlay()
      player.play()
      self.sfxPlayer = player
    } catch {
      // Silently ignore audio errors so UI never breaks
    }
  }
}
