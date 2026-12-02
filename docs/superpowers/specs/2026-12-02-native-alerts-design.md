# Native Alerts — Design

## Intent

An app using this plugin shows alerts with `showCupertinoDialog`, which Flutter
draws to imitate the old iOS alert. We want real system alerts
(`UIAlertController` on iOS, `NSAlert` on macOS), so they get the current
system look (Liquid Glass on iOS 26), animation, haptics, Dynamic Type and
VoiceOver behaviour for free, and keep tracking Apple's design.

The app's dialogs are plain: title, message, buttons. Success is that each
`showCupertinoDialog` call site becomes a `showCNAlert` call with no platform
checks and no loss of behaviour.

## Goals

- `showCNAlert` — a function, not a widget — that shows a native alert and
  returns the value of the tapped action.
- Default and destructive action styles, mirroring `CupertinoDialogAction`'s
  `isDefaultAction` / `isDestructiveAction`.
- iOS and macOS parity, demo page, tests, README entry.
- Fallback to `showCupertinoDialog` + `CupertinoAlertDialog` where native
  views aren't supported (`supportsNativeViews` is false), so call sites stay
  platform-agnostic.

## Non-goals

Text fields, action sheets, custom content widgets, macOS suppression
checkbox / accessory views, custom icons, a cancel-style flag.

## Anti-goals

- Anything that makes the alert look or behave like Flutter's, rather than
  the system's, on iOS/macOS.
- Call sites needing `Platform` checks.

## Approaches

- **A. Plugin-wide method channel + `showCNAlert` function — chosen.** Fits
  the imperative, awaitable nature of an alert; makes migration a near
  mechanical rename. Cost: a second pattern in the plugin alongside platform
  views, which the rules doc must describe.
- **B. Invisible platform view that presents the alert.** Reuses
  `NativeViewState`, but ties the alert to a mounted widget and has no clean
  way to `await` the result. Rejected.
- **Pigeon** (generated typed channels): rejected — the project has no
  codegen, and one method doesn't justify adding it.

## Design

### Dart API (`lib/components/alert.dart`, exported)

```dart
class CNAlertAction<T> {
  const CNAlertAction({
    required this.label,
    this.value,
    this.isDefaultAction = false,
    this.isDestructiveAction = false,
  });
  final String label;
  final T? value;
  final bool isDefaultAction;
  final bool isDestructiveAction;
}

Future<T?> showCNAlert<T>(
  BuildContext context, {
  String? title,
  String? message,
  required List<CNAlertAction<T>> actions,
});
```

- Returns the tapped action's `value`; `null` if the alert closes without
  one. (Our call: results come back as values, as with `Navigator.pop`,
  instead of per-action `onPressed` callbacks.)
- Asserts `actions` is non-empty (a native alert with no buttons can't be
  dismissed).

### Channel

- Name `cupertino_native`, one method:
  `showAlert {title, message, actions: [{label, isDefault, isDestructive}]}`.
  Keys are always sent; `null` title/message means none.
- Reply: the tapped action's index (`int`), or `null`.
- Failure to present (no window / view controller) replies with a
  `FlutterError`, which surfaces as a `PlatformException`. No silent fallback.

### iOS

- Handler registered in `CupertinoNativePlugin.register` alongside the view
  factories, in its own file under `Support/` or a new folder
  (builder's call).
- `UIAlertController(style: .alert)`; actions added in order; destructive →
  `.destructive`, others `.default`; the `isDefault` action becomes
  `preferredAction` (bold).
- Presented from the top-most view controller of the Flutter window.

### macOS

- Same registration shape in the macOS plugin.
- `NSAlert` with `messageText` = title and `informativeText` = message.
- Shown as a sheet on the Flutter view's window (`beginSheetModal`), falling
  back to `runModal()` if there's no window.
- `NSAlert` treats the first button as default (Return key): the `isDefault`
  action is added first, the rest keep their relative order. Reply maps the
  `NSApplication.ModalResponse` back to the original Dart index.
  Destructive actions set `hasDestructiveAction` on the button.

### Tests and demo

- Unit tests with a mocked `cupertino_native` channel: sent args, index →
  value mapping, `null` reply, fallback dialog on a non-Apple platform.
- Demo page `example/lib/demos/alert.dart` + entry in `example/lib/main.dart`
  with a plain alert, a default/destructive confirm, and a message-only alert.
- `README.md` section; `.claude/rules/platform-views.md` gets a short section
  on plugin-wide (non-view) channel calls so future features follow the same
  shape.

## Left to the builder

File placement of the Swift handlers, how the top view controller is found,
and whether a native integration test is worth adding.
