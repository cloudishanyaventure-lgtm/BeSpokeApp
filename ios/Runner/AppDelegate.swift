import Flutter
import PDFKit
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
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BespokeNative") else { return }
    FlutterMethodChannel(name: "bespoke/native", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        let args = call.arguments as? [String: Any]
        switch call.method {
        case "renderPdf":
          guard let data = (args?["bytes"] as? FlutterStandardTypedData)?.data else {
            return result(FlutterError(code: "args", message: "No PDF", details: nil))
          }
          let width = CGFloat(args?["width"] as? Int ?? 1200)
          DispatchQueue.global(qos: .userInitiated).async {
            guard let doc = PDFDocument(data: data) else {
              return DispatchQueue.main.async {
                result(FlutterError(code: "pdf", message: "Unreadable PDF", details: nil))
              }
            }
            var pages: [FlutterStandardTypedData] = []
            for i in 0..<doc.pageCount {
              guard let page = doc.page(at: i) else { continue }
              let box = page.bounds(for: .mediaBox)
              let size = CGSize(width: width, height: width * box.height / box.width)
              if let png = page.thumbnail(of: size, for: .mediaBox).pngData() {
                pages.append(FlutterStandardTypedData(bytes: png))
              }
            }
            DispatchQueue.main.async { result(pages) }
          }
        case "openUrl":
          guard let s = args?["url"] as? String, let url = URL(string: s) else { return result(false) }
          UIApplication.shared.open(url) { result($0) }
        case "share":
          let text = args?["text"] as? String ?? ""
          let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
          let root = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.windows.first(where: { $0.isKeyWindow })?.rootViewController }.first
          sheet.popoverPresentationController?.sourceView = root?.view
          root?.present(sheet, animated: true)
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
  }
}
