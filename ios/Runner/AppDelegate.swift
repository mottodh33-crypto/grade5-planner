import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var screenshotChannel: FlutterMethodChannel?
  private var shareChannel: FlutterMethodChannel?
  private var screenshotObserver: NSObjectProtocol?

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "ModuExamNativeBridge") else {
      return
    }
    let messenger = registrar.messenger()

    screenshotChannel = FlutterMethodChannel(
      name: "com.modunaesin.app/screenshot",
      binaryMessenger: messenger
    )
    if screenshotObserver == nil {
      screenshotObserver = NotificationCenter.default.addObserver(
        forName: UIApplication.userDidTakeScreenshotNotification,
        object: nil,
        queue: .main
      ) { [weak self] _ in
        self?.screenshotChannel?.invokeMethod("onScreenshotDetected", arguments: nil)
      }
    }

    shareChannel = FlutterMethodChannel(
      name: "com.modunaesin.app/dnd",
      binaryMessenger: messenger
    )
    shareChannel?.setMethodCallHandler { [weak self] call, result in
      guard let self = self else {
        result(false)
        return
      }
      let args = call.arguments as? [String: Any]
      switch call.method {
      case "sharePngImage":
        guard
          let typedData = args?["bytes"] as? FlutterStandardTypedData,
          !typedData.data.isEmpty
        else {
          result(false)
          return
        }
        let caption = args?["caption"] as? String ?? ""
        result(self.presentSystemShare(data: typedData.data, caption: caption))

      case "sharePngToInstagramStory":
        guard
          let typedData = args?["bytes"] as? FlutterStandardTypedData,
          !typedData.data.isEmpty
        else {
          result("failed")
          return
        }
        let caption = args?["caption"] as? String ?? ""
        if let storiesUrl = URL(string: "instagram-stories://share"),
           UIApplication.shared.canOpenURL(storiesUrl) {
          let pasteboardItems: [[String: Any]] = [
            ["com.instagram.sharedSticker.backgroundImage": typedData.data]
          ]
          let options: [UIPasteboard.OptionsKey: Any] = [
            .expirationDate: Date().addingTimeInterval(300)
          ]
          UIPasteboard.general.setItems(pasteboardItems, options: options)
          UIApplication.shared.open(storiesUrl, options: [:], completionHandler: nil)
          result("instagram_story")
        } else {
          result(self.presentSystemShare(data: typedData.data, caption: caption) ? "system_share" : "failed")
        }

      case "savePngToGallery":
        result(false)

      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private func topViewController() -> UIViewController? {
    let connectedScenes = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
    let keyWindow = connectedScenes
      .flatMap { $0.windows }
      .first { $0.isKeyWindow } ?? window
    var controller = keyWindow?.rootViewController
    while let presented = controller?.presentedViewController {
      controller = presented
    }
    return controller
  }

  private func presentSystemShare(data: Data, caption: String) -> Bool {
    guard let image = UIImage(data: data), let presenter = topViewController() else {
      return false
    }
    var items: [Any] = [image]
    if !caption.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
      items.append(caption)
    }
    let activity = UIActivityViewController(activityItems: items, applicationActivities: nil)
    if let popover = activity.popoverPresentationController {
      popover.sourceView = presenter.view
      popover.sourceRect = CGRect(
        x: presenter.view.bounds.midX,
        y: presenter.view.bounds.midY,
        width: 1,
        height: 1
      )
      popover.permittedArrowDirections = []
    }
    DispatchQueue.main.async {
      presenter.present(activity, animated: true, completion: nil)
    }
    return true
  }

  deinit {
    if let observer = screenshotObserver {
      NotificationCenter.default.removeObserver(observer)
    }
  }
}
