import Flutter
import UIKit

public class CupertinoNativePlugin: NSObject, FlutterPlugin {
  /// Every platform view the plugin provides. Adding a component means adding
  /// its view class here; the view type comes from the class.
  private static let viewClasses: [NativeView.Type] = [
    CupertinoButtonPlatformView.self,
    CupertinoIconPlatformView.self,
    CupertinoPopupMenuButtonPlatformView.self,
    CupertinoSegmentedControlPlatformView.self,
    CupertinoSliderPlatformView.self,
    CupertinoSwitchPlatformView.self,
    CupertinoTabBarPlatformView.self,
  ]

  private let registrar: FlutterPluginRegistrar

  private init(registrar: FlutterPluginRegistrar) {
    self.registrar = registrar
  }

  public static func register(with registrar: FlutterPluginRegistrar) {
    for viewClass in viewClasses {
      registrar.register(
        NativeViewFactory(viewClass, messenger: registrar.messenger()),
        withId: viewClass.viewType
      )
    }

    // Plugin-wide calls that aren't tied to a platform view.
    let channel = FlutterMethodChannel(name: "cupertino_native", binaryMessenger: registrar.messenger())
    registrar.addMethodCallDelegate(CupertinoNativePlugin(registrar: registrar), channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "showAlert":
      AlertPresenter.show(ChannelArgs(call.arguments), from: registrar.viewController, result: result)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
