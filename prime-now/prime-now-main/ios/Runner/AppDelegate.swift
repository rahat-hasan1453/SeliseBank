import Flutter
import SwiftUI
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
    let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "PNGlass")
    registrar?.register(PNGlassViewFactory(), withId: "pn/glass")
  }
}

// MARK: - Native Liquid Glass (Flutter `PNNativeGlass`)

/// Platform view behind Flutter's `PNNativeGlass`: a SwiftUI shape with Apple's
/// `.glassEffect()` on iOS 26+, `.ultraThinMaterial` before that. Flutter draws
/// the control's content on top; this view only provides the material.
final class PNGlassViewFactory: NSObject, FlutterPlatformViewFactory {
  func create(withFrame frame: CGRect, viewIdentifier viewId: Int64, arguments args: Any?) -> FlutterPlatformView {
    PNGlassPlatformView(frame: frame, args: args as? [String: Any] ?? [:])
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    FlutterStandardMessageCodec.sharedInstance()
  }
}

final class PNGlassPlatformView: NSObject, FlutterPlatformView {
  private let host: UIHostingController<PNGlassShape>

  init(frame: CGRect, args: [String: Any]) {
    let radius = (args["radius"] as? NSNumber)?.doubleValue ?? -1 // < 0 = capsule
    let tint = (args["tint"] as? NSNumber).map { Color(uiColor: UIColor(argb: $0.uint32Value)) }
    let dark = (args["dark"] as? Bool) ?? true
    let shape = PNGlassShape(
      radius: radius,
      tint: tint,
      clear: (args["variant"] as? String) == "clear",
      interactive: (args["interactive"] as? Bool) ?? false,
      dark: dark
    )
    host = UIHostingController(rootView: shape)
    // Match Flutter's brightness: without this the glass renders in light
    // appearance and reads as a milky slab over the dark app.
    host.overrideUserInterfaceStyle = dark ? .dark : .light
    host.view.backgroundColor = .clear
    host.view.frame = frame
    if #available(iOS 16.4, *) { host.safeAreaRegions = [] }
    super.init()
  }

  func view() -> UIView { host.view }
}

struct PNGlassShape: View {
  let radius: Double
  let tint: Color?
  /// `Glass.clear` (more transparent, for the Dock) instead of `Glass.regular`.
  let clear: Bool
  let interactive: Bool
  let dark: Bool

  var body: some View {
    Group {
      if #available(iOS 26.0, *) {
        if radius < 0 {
          Color.clear.glassEffect(glass, in: Capsule())
        } else {
          Color.clear.glassEffect(glass, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
        }
      } else if radius < 0 {
        Capsule().fill(.ultraThinMaterial)
      } else {
        RoundedRectangle(cornerRadius: radius, style: .continuous).fill(.ultraThinMaterial)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .ignoresSafeArea()
    .environment(\.colorScheme, dark ? .dark : .light)
  }

  @available(iOS 26.0, *)
  private var glass: Glass {
    var g: Glass = clear ? .clear : .regular
    if let tint { g = g.tint(tint) }
    if interactive { g = g.interactive() }
    return g
  }
}

extension UIColor {
  convenience init(argb: UInt32) {
    self.init(
      red: CGFloat((argb >> 16) & 0xFF) / 255,
      green: CGFloat((argb >> 8) & 0xFF) / 255,
      blue: CGFloat(argb & 0xFF) / 255,
      alpha: CGFloat((argb >> 24) & 0xFF) / 255
    )
  }
}
