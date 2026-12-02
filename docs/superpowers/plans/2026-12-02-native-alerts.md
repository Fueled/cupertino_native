# Native Alerts Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** `showCNAlert` shows a real `UIAlertController` / `NSAlert` from Flutter and returns the tapped action's value, as a drop-in replacement for `showCupertinoDialog` + `CupertinoAlertDialog`.

**Architecture:** A plugin-wide `MethodChannel('cupertino_native')` (the plugin's first non-platform-view channel) carries one method, `showAlert`. The plugin class on each platform becomes a method-call delegate and presents the alert from the registrar's view controller (iOS) or window (macOS), replying with the tapped action's index. Where `supportsNativeViews` is false, Dart falls back to `showCupertinoDialog`.

**Tech Stack:** Flutter/Dart (`flutter_test`), Swift (UIKit, AppKit), Swift Package Manager + podspecs (pick up new files automatically).

**Spec:** `docs/superpowers/specs/2026-12-02-native-alerts-design.md`

## Global Constraints

- Minimum OS: iOS 17.0, macOS 12.0.
- Channel name `cupertino_native`; method `showAlert`; args `{title, message, actions: [{label, isDefault, isDestructive}], isDark}` — every key always sent, `null` = none. Reply: `int` index into `actions`, or `null`.
- Public Dart names: `showCNAlert`, `CNAlertAction` (fields `label`, `value`, `isDefaultAction`, `isDestructiveAction`).
- Parity: iOS and macOS both implemented, demo page shows it.
- No custom content, text fields, action sheets, cancel flag, macOS checkbox/icon.
- Repo git rules: Dart, iOS, macOS and demo changes land in **one** commit (Task 4). Docs (README, rules) are a separate `docs(...)` commit. Never `git add .`.

## Review Focus

1. **App theme vs system appearance.** The demo app (and real apps) can force dark mode via `CupertinoThemeData.brightness`; platform views follow it via `setBrightness`. An alert that ignores it would flash light-on-dark. Expected: the alert matches `CupertinoTheme.brightnessOf(context)`. (Plan call beyond the spec: send `isDark`; native sets `overrideUserInterfaceStyle` / `NSAlert.window.appearance`.) Pinned by Task 1 test `sends isDark from the theme` and manual checks in Tasks 2–3.
2. **Something is already presented natively** (e.g. a popup menu or another alert is open). Expected: the new alert appears on top, not silently dropped. Pinned by Task 2 Step 2 (present from the top-most `presentedViewController`), checked with the demo's "Two alerts" button in Task 4.
3. **Two `showCNAlert` calls in flight.** Expected: each future resolves with its own result. Pinned by Task 1 test `concurrent alerts resolve independently`; native: macOS queues sheets, iOS stacks presentations — checked with "Two alerts" in Task 4.
4. **More than one action flagged default.** iOS `preferredAction` and macOS's Return-key button can only be one. Expected: rejected early. Pinned by Task 1 `assert` + test.
5. **Default action not first on macOS.** Reordering for `NSAlert` must not change which value comes back. Pinned by Task 3 manual check: the demo's confirm alert has the default action second in Dart order.

---

### Task 1: Dart API, channel call, fallback

**Files:**
- Create: `lib/components/alert.dart`
- Modify: `lib/cupertino_native.dart` (add `export 'components/alert.dart';` in alphabetical order)
- Test: `test/alert_test.dart`

**Interfaces:**
- Consumes: `supportsNativeViews` from `lib/channel/native_view_state.dart`.
- Produces:
  - `class CNAlertAction<T> { const CNAlertAction({required String label, T? value, bool isDefaultAction = false, bool isDestructiveAction = false}); }`
  - `Future<T?> showCNAlert<T>(BuildContext context, {String? title, String? message, required List<CNAlertAction<T>> actions})`
  - Channel contract in Global Constraints (consumed by Tasks 2–3).

- [ ] **Step 1: Write failing tests in `test/alert_test.dart`**

Mock the channel with `tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('cupertino_native'), ...)`, recording calls. Native tests use `variant: TargetPlatformVariant.only(TargetPlatform.iOS)`; fallback tests use `TargetPlatform.android`. Use a `CupertinoApp` with a `Builder` to get a context; start `showCNAlert` without awaiting, then `pump`.

```dart
testWidgets('sends title, message and actions', ...)
  // actions: Cancel(value: false, isDefaultAction: true), Delete(value: true, isDestructiveAction: true)
  expect(call.method, 'showAlert');
  expect(call.arguments, {
    'title': 'Delete item?',
    'message': 'This can’t be undone.',
    'actions': [
      {'label': 'Cancel', 'isDefault': true, 'isDestructive': false},
      {'label': 'Delete', 'isDefault': false, 'isDestructive': true},
    ],
    'isDark': false,
  });

testWidgets('null title and message are still sent', ...)
  expect((call.arguments as Map).containsKey('title'), isTrue);
  expect(call.arguments['title'], isNull);
  expect(call.arguments['message'], isNull);

testWidgets('returns the value of the tapped index', ...)
  // handler returns 1
  expect(await future, true);

testWidgets('returns null when native replies null', ...)
  expect(await future, isNull);

testWidgets('sends isDark from the theme', ...)
  // CupertinoApp(theme: CupertinoThemeData(brightness: Brightness.dark))
  expect(call.arguments['isDark'], isTrue);

testWidgets('concurrent alerts resolve independently', ...)
  // handler replies 0 to the first call and 1 to the second
  expect(await first, 'a'); expect(await second, 'd');

testWidgets('more than one default action asserts', ...)
  expect(() => showCNAlert(context, actions: [two defaults]), throwsAssertionError);

testWidgets('empty actions asserts', ...)  // throwsAssertionError

testWidgets('falls back to CupertinoAlertDialog off Apple platforms', ...)  // android variant
  // no channel call recorded; find.byType(CupertinoAlertDialog) findsOneWidget;
  // find.text('Delete item?') and the message are shown;
  // the 'Delete' CupertinoDialogAction has isDestructiveAction true, 'Cancel' has isDefaultAction true;
  // tap 'Delete', pumpAndSettle → future completes with true, dialog gone.
```

- [ ] **Step 2: Run tests to verify they fail**

Run: `flutter test test/alert_test.dart`
Expected: compile failure — `showCNAlert` / `CNAlertAction` not defined.

- [ ] **Step 3: Implement `lib/components/alert.dart` and export it**

`const MethodChannel _channel = MethodChannel('cupertino_native');` lives in this file (only user for now). `showCNAlert` asserts `actions.isNotEmpty` and `actions.where((a) => a.isDefaultAction).length <= 1`. If `!supportsNativeViews`: `showCupertinoDialog<T>` with `CupertinoAlertDialog(title: title == null ? null : Text(title), content: message == null ? null : Text(message), actions: [CupertinoDialogAction(isDefaultAction: …, isDestructiveAction: …, onPressed: () => Navigator.pop(dialogContext, action.value), child: Text(action.label))])`. Otherwise `invokeMethod<int>('showAlert', {...})` with `isDark: CupertinoTheme.brightnessOf(context) == Brightness.dark` (read before the `await`), and map the index to `actions[index].value`. Dartdoc on both public symbols, in the style of `lib/components/popup_menu_button.dart`, including a short migration note from `showCupertinoDialog`.

- [ ] **Step 4: Run tests to verify they pass**

Run: `flutter test test/alert_test.dart && flutter analyze`
Expected: all tests pass; `No issues found!`

### Task 2: iOS native alert

**Files:**
- Create: `ios/cupertino_native/Sources/cupertino_native/Support/AlertPresenter.swift`
- Modify: `ios/cupertino_native/Sources/cupertino_native/CupertinoNativePlugin.swift`

**Interfaces:**
- Consumes: channel contract (Global Constraints); `ChannelArgs` (`string`, `bool`, `argsList`).
- Produces: `enum AlertPresenter { static func show(_ args: ChannelArgs, from presenter: UIViewController?, result: @escaping FlutterResult) }`

- [ ] **Step 1: Make the plugin a method-call delegate**

`CupertinoNativePlugin` keeps view registration unchanged, and additionally creates an instance holding the registrar, creates `FlutterMethodChannel(name: "cupertino_native", binaryMessenger: registrar.messenger())`, and calls `registrar.addMethodCallDelegate(instance, channel:)`. `handle(_:result:)`: `"showAlert"` → `AlertPresenter.show(ChannelArgs(call.arguments), from: registrar.viewController, result: result)`; anything else → `FlutterMethodNotImplemented`.

- [ ] **Step 2: Implement `AlertPresenter.show`**

`UIAlertController(title:message:preferredStyle: .alert)`; actions in Dart order, style `.destructive` if `isDestructive` else `.default`, handler replies `result(index)`; the `isDefault` action becomes `preferredAction`; `overrideUserInterfaceStyle` from `isDark` (`.dark` / `.light`; `nil` → `.unspecified`). Present from the top-most view controller: start at `presenter`, follow `presentedViewController` to the end. If `presenter` is nil, `result(FlutterError(code: "no_presenter", message: "No view controller to present the alert from", details: nil))`.

- [ ] **Step 3: Compile-check**

Run: `cd example && flutter build ios --debug --no-codesign`
Expected: `✓ Built build/ios/iphoneos/Runner.app`

(Manual Review Focus checks for iOS run in Task 4, once the demo exists.)

### Task 3: macOS native alert

**Files:**
- Create: `macos/cupertino_native/Sources/cupertino_native/Support/AlertPresenter.swift`
- Modify: `macos/cupertino_native/Sources/cupertino_native/CupertinoNativePlugin.swift`

**Interfaces:**
- Consumes: channel contract; macOS `ChannelArgs`.
- Produces: `enum AlertPresenter { static func show(_ args: ChannelArgs, in window: NSWindow?, result: @escaping FlutterResult) }`

- [ ] **Step 1: Make the plugin a method-call delegate**

Same shape as Task 2 Step 1, with `registrar.messenger` (property on macOS) and `window: registrar.view?.window`.

- [ ] **Step 2: Implement `AlertPresenter.show`**

`NSAlert` with `messageText = title ?? ""`, `informativeText = message ?? ""`, `appearance` on `alert.window` from `isDark` (`.darkAqua` / `.aqua`; `nil` → leave unset). Button order: the `isDefault` action first, then the rest in Dart order; keep an `order: [Int]` of Dart indices. Each button: `hasDestructiveAction = isDestructive`. Response → `order[response.rawValue - NSApplication.ModalResponse.alertFirstButtonReturn.rawValue]` → `result(index)`. Show with `beginSheetModal(for: window)` when `window` is non-nil, else `runModal()`.

- [ ] **Step 3: Compile-check**

Run: `cd example && flutter build macos --debug`
Expected: `✓ Built build/macos/Build/Products/Debug/cupertino_native_example.app`

### Task 4: Demo page, docs, commit

**Files:**
- Create: `example/lib/demos/alert.dart`
- Modify: `example/lib/main.dart` (import + list entry titled `Alert`, styled like its neighbours, appended after `Tab Bar`)
- Modify: `README.md` (new `### Alert` section after `### Tab Bar`, code sample from the spec; no screenshot until one is taken)
- Modify: `.claude/rules/platform-views.md` (short section "Plugin-wide calls": channel `cupertino_native`, the plugin class is the method-call delegate, presenters live in `Support/`, use for modal/imperative features that aren't views; parity rule still applies)

- [ ] **Step 1: Write the demo page**

`AlertDemoPage` (stateful, styled like `example/lib/demos/switch.dart`): three `CupertinoButton`s — "Simple alert" (title + message, one `OK` action), "Confirm delete" (`Cancel` with `value: false`, then `Delete` with `value: true, isDefaultAction: true, isDestructiveAction: true` — default deliberately second, Review Focus 5), "Message only" (no title), and "Two alerts" (calls `showCNAlert` twice without awaiting between, values `'first'` / `'second'` — Review Focus 2 and 3, since a visible native alert blocks further taps). Show the last result as `Text('Result: $_result')`.

- [ ] **Step 2: Manual check on iOS simulator and macOS**

Run: `cd example && flutter run -d <ios-simulator-id>` then `flutter run -d macos`.
Expected on both: native alerts appear; "Confirm delete" shows Delete in red and as default (bold on iOS, Return key on macOS), tapping Delete shows `Result: true`, Cancel shows `Result: false`; toggling the app's dark mode makes the alert dark; "Two alerts" shows both alerts in turn (iOS: second on top of the first; macOS: second sheet after the first closes) and both results arrive.

- [ ] **Step 3: Full verification**

Run: `dart fix --apply && dart format . && flutter analyze && flutter test`
Expected: `No issues found!`, all tests pass.

- [ ] **Step 4: Commit feature, then docs**

```bash
git status
git add lib/components/alert.dart lib/cupertino_native.dart test/alert_test.dart \
  ios/cupertino_native/Sources/cupertino_native/CupertinoNativePlugin.swift \
  ios/cupertino_native/Sources/cupertino_native/Support/AlertPresenter.swift \
  macos/cupertino_native/Sources/cupertino_native/CupertinoNativePlugin.swift \
  macos/cupertino_native/Sources/cupertino_native/Support/AlertPresenter.swift \
  example/lib/demos/alert.dart example/lib/main.dart
git diff --staged
git commit -m "feat(alert): add native alerts"
git add README.md .claude/rules/platform-views.md
git diff --staged
git commit -m "docs(alert): document alerts and plugin-wide calls"
git status
```

No integration test: native alerts aren't findable by Flutter finders and can't be dismissed from the test, so the manual check in Step 2 covers the native path.
