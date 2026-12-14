import Cocoa
import FlutterMacOS
import window_manager

class MainFlutterWindow: NSWindow {
  private var panicSwitch: PanicSwitchChannel?

  override func awakeFromNib() {
    // Debug builds stop here if a Flutter upgrade renamed a selector, which
    // would leave that override of LeanDartProject a silent no-op.
    for selector in ["enableWideGamut", "enableSDFs", "ICUDataPath"] {
      assert(
        FlutterDartProject.instancesRespond(to: NSSelectorFromString(selector)),
        "FlutterDartProject no longer has \(selector); see LeanDartProject")
    }
    let flutterViewController = FlutterViewController(project: LeanDartProject())
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)
    Self.letMouseThroughDropTarget(in: flutterViewController.view)

    // The unread count on the Dock icon (lib/core/platform/app_icon_badge.dart).
    FlutterMethodChannel(
      name: "worknexus/app_icon_badge",
      binaryMessenger: flutterViewController.engine.binaryMessenger
    ).setMethodCallHandler { call, result in
      guard call.method == "set" else {
        result(FlutterMethodNotImplemented)
        return
      }
      let label = (call.arguments as? [String: Any])?["label"] as? String ?? ""
      NSApp.dockTile.badgeLabel = label.isEmpty ? nil : label
      result(nil)
    }

    // The panic switch ("Thầy vô"): app switching and the floating button.
    panicSwitch = PanicSwitchChannel(messenger: flutterViewController.engine.binaryMessenger)

    super.awakeFromNib()
  }

  // desktop_drop (0.8.x) lays its DropTarget view over the whole Flutter view,
  // and the stock NSView hitTest makes it the view under the mouse
  // everywhere. WKWebView only passes a mouse move to its page when the
  // window's hit test lands inside the web view, so a mini app's page never
  // saw hover (:hover, mouseenter — ZenTao's submenus). Hit-testing through
  // it puts the platform views back under the mouse; file drops still reach
  // it, as AppKit finds a drag destination by registerForDraggedTypes, not by
  // hitTest.
  private static func letMouseThroughDropTarget(in view: NSView) {
    let selector = #selector(NSView.hitTest(_:))
    guard let method = class_getInstanceMethod(NSView.self, selector) else { return }
    let passThrough: @convention(block) (NSView, NSPoint) -> NSView? = { _, _ in nil }
    for target in view.subviews
    where String(describing: type(of: target)) == "DropTarget" {
      // Added to DropTarget itself (it has no hitTest of its own), so no
      // other NSView is touched.
      class_addMethod(
        type(of: target),
        selector,
        imp_implementationWithBlock(passThrough),
        method_getTypeEncoding(method)
      )
    }
  }

  // The Flutter title bar (TitleBar, AppSizes.macTitleBarHeight) is 52pt
  // tall; the traffic lights are centred in it, 19pt in from the left and
  // top — where a unified toolbar puts them. An empty toolbar did that, but
  // since macOS 26 it also rounds the window's corners to 26pt instead of
  // the 16pt of a window without one, so the lights are placed by hand.
  private static let titleBarHeight: CGFloat = 52
  private static let trafficLightInset: CGFloat = 19
  private static let trafficLightSpacing: CGFloat = 23
  private static let trafficLights: [NSWindow.ButtonType] = [
    .closeButton, .miniaturizeButton, .zoomButton,
  ]

  // AppKit puts the traffic lights back in its own title bar whenever it lays
  // the window out (resizing, style changes); they are moved after each
  // pass, before it is drawn.
  override func layoutIfNeeded() {
    super.layoutIfNeeded()
    placeTrafficLights()
  }

  private func placeTrafficLights() {
    // Full screen shows the system's own title bar on hover.
    guard !styleMask.contains(.fullScreen),
      let titleBar = standardWindowButton(.closeButton)?.superview,
      let container = titleBar.superview
    else { return }
    let height = Self.titleBarHeight
    var bar = container.frame
    if bar.height != height || bar.minY != frame.height - height {
      bar.size.height = height
      bar.origin.y = frame.height - height
      container.frame = bar
    }
    for (i, type) in Self.trafficLights.enumerated() {
      guard let button = standardWindowButton(type) else { continue }
      let origin = NSPoint(
        x: Self.trafficLightInset + CGFloat(i) * Self.trafficLightSpacing,
        y: ((titleBar.frame.height - button.frame.height) / 2).rounded()
      )
      if button.frame.origin != origin { button.setFrameOrigin(origin) }
    }
  }

  // Keeps the window hidden until Dart has applied the window options (the
  // hidden title bar, the saved placement) and shows it. Without this macOS
  // puts the nib's titled window on screen at launch, and
  // DesktopWindowService.initialize() takes a visible window for a hot
  // restart and leaves the native title bar on.
  override public func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    hiddenWindowAtLaunch()
  }
}

/// Turns off two Impeller defaults on macOS that Flutter offers no setting
/// for, each holding hundreds of MB of GPU memory. Both are private selectors
/// of FlutterDartProject, asked by the engine (and the view controller). After
/// a Flutter upgrade, re-check both with `footprint -p <pid>` ("Owned physical
/// footprint (unmapped) (graphics)" is the GPU memory).
///
/// - `enableWideGamut`: draws in sRGB instead of wide gamut, which makes every
///   window surface and offscreen layer 64-bit and decodes P3 photos to 64-bit
///   textures. Measured on a 3448×2168 window: ~300 MB at launch (GPU
///   560 → 286 MB), ~470 MB with a ticket of images open. The app's colours
///   are sRGB; only P3 photos lose a little saturation. `vmmap <pid> | grep
///   FlutterMacOS` shows the surface as `(BGRA)`, not `(w40a)`.
/// - `enableSDFs`: draws shapes the way Impeller does on iOS and Android
///   (where SDFs are off by default) instead of the SDF path macOS forces on
///   since flutter#186265. The SDF path held ~274 MB of GPU memory from launch
///   (launch 532 → 226 MB, GPU 284 → 10 MB). The engine logs "Using the
///   Impeller rendering backend (Metal)" rather than "(MetalSDF)".
///
/// Being a subclass has a cost of its own: the engine looks for `icudtl.dat`
/// in `Bundle(for: type(of: self))`, which is now the app, not
/// FlutterMacOS.framework where the file is. Without ICU data the Dart regexp
/// `\p{Extended_Pictographic}` (sticker suggestions) throws, and the engine
/// logs `Failed to find path for "icudtl.dat"` at launch. `ICUDataPath`
/// points it back at the framework.
class LeanDartProject: FlutterDartProject {
  @objc func enableWideGamut() -> Bool { false }
  @objc func enableSDFs() -> Bool { false }
  @objc func ICUDataPath() -> String? {
    Bundle(for: FlutterDartProject.self).path(forResource: "icudtl.dat", ofType: nil)
  }
}
