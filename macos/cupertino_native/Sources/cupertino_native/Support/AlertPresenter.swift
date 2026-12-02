import Cocoa
import FlutterMacOS

/// Shows `showAlert` calls from Dart as an `NSAlert` and replies with the
/// tapped action's index.
enum AlertPresenter {
  static func show(_ args: ChannelArgs, in window: NSWindow?, result: @escaping FlutterResult) {
    let actions = args.argsList("actions")
    // NSAlert binds its first button to Return, so the default action goes
    // first. `order` maps button position back to the Dart index.
    let defaultIndex = actions.firstIndex { $0.bool("isDefault") == true }
    var order = Array(actions.indices)
    if let defaultIndex {
      order.remove(at: defaultIndex)
      order.insert(defaultIndex, at: 0)
    }

    let alert = NSAlert()
    alert.messageText = args.string("title") ?? ""
    alert.informativeText = args.string("message") ?? ""
    for index in order {
      let button = alert.addButton(withTitle: actions[index].string("label") ?? "")
      button.hasDestructiveAction = actions[index].bool("isDestructive") == true
    }
    switch args.bool("isDark") {
    case true?: alert.window.appearance = NSAppearance(named: .darkAqua)
    case false?: alert.window.appearance = NSAppearance(named: .aqua)
    case nil: break
    }

    let reply = { (response: NSApplication.ModalResponse) in
      let position = response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
      result(order.indices.contains(position) ? order[position] : nil)
    }
    if let window {
      alert.beginSheetModal(for: window, completionHandler: reply)
    } else {
      reply(alert.runModal())
    }
  }
}
