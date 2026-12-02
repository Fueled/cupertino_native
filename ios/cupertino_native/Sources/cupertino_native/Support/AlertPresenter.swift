import Flutter
import UIKit

/// Shows `showAlert` calls from Dart as a `UIAlertController` and replies with
/// the tapped action's index.
enum AlertPresenter {
  static func show(_ args: ChannelArgs, from presenter: UIViewController?, result: @escaping FlutterResult) {
    guard let presenter else {
      result(FlutterError(code: "no_presenter", message: "No view controller to present the alert from", details: nil))
      return
    }

    let alert = UIAlertController(
      title: args.string("title"),
      message: args.string("message"),
      preferredStyle: .alert
    )
    for (index, action) in args.argsList("actions").enumerated() {
      let alertAction = UIAlertAction(
        title: action.string("label"),
        style: action.bool("isDestructive") == true ? .destructive : .default
      ) { _ in result(index) }
      alert.addAction(alertAction)
      if action.bool("isDefault") == true { alert.preferredAction = alertAction }
    }
    switch args.bool("isDark") {
    case true?: alert.overrideUserInterfaceStyle = .dark
    case false?: alert.overrideUserInterfaceStyle = .light
    case nil: alert.overrideUserInterfaceStyle = .unspecified
    }
    present(alert, over: presenter)
  }

  /// Presents over whatever is already shown (menus, other alerts). UIKit
  /// drops a presentation started while another is animating in, so wait for
  /// that transition to finish first.
  private static func present(_ alert: UIAlertController, over presenter: UIViewController) {
    var top = presenter
    while let presented = top.presentedViewController { top = presented }
    if let coordinator = top.transitionCoordinator {
      coordinator.animate(alongsideTransition: nil) { _ in present(alert, over: presenter) }
      return
    }
    top.present(alert, animated: true)
  }
}
