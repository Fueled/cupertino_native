import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';

import '../channel/native_view_state.dart';

/// The plugin-wide channel for calls that aren't tied to a platform view.
const MethodChannel _channel = MethodChannel('cupertino_native');

/// A button in an alert shown with [showCNAlert].
///
/// Mirrors [CupertinoDialogAction]'s flags. Instead of an `onPressed`
/// callback, the tapped action's [value] is returned from [showCNAlert].
class CNAlertAction<T> {
  /// Creates an alert action.
  const CNAlertAction({
    required this.label,
    this.value,
    this.isDefaultAction = false,
    this.isDestructiveAction = false,
  });

  /// The button's title.
  final String label;

  /// Returned from [showCNAlert] when this action is tapped.
  final T? value;

  /// Whether this is the alert's preferred action (bold on iOS, bound to
  /// Return on macOS). At most one action may set it.
  final bool isDefaultAction;

  /// Whether the action deletes or discards something (shown in red).
  final bool isDestructiveAction;
}

/// Shows a native alert (`UIAlertController` on iOS, `NSAlert` on macOS) and
/// returns the [CNAlertAction.value] of the tapped action, or null if the
/// alert closed without one.
///
/// On other platforms it shows a [CupertinoAlertDialog] instead, so call sites
/// need no platform checks. Replacing `showCupertinoDialog` is mostly a
/// rename:
///
/// ```dart
/// final delete = await showCNAlert<bool>(
///   context,
///   title: 'Delete item?',
///   message: 'This can’t be undone.',
///   actions: const [
///     CNAlertAction(label: 'Cancel', value: false),
///     CNAlertAction(label: 'Delete', value: true, isDestructiveAction: true),
///   ],
/// );
/// ```
///
/// On macOS the alert is a sheet on the app's window. The alert follows the
/// app's [CupertinoTheme] brightness.
Future<T?> showCNAlert<T>(
  BuildContext context, {
  String? title,
  String? message,
  required List<CNAlertAction<T>> actions,
}) async {
  assert(actions.isNotEmpty, 'An alert needs at least one action.');
  assert(
    actions.where((a) => a.isDefaultAction).length <= 1,
    'At most one action can be the default action.',
  );

  if (!supportsNativeViews) {
    return showCupertinoDialog<T>(
      context: context,
      builder: (dialogContext) => CupertinoAlertDialog(
        title: title == null ? null : Text(title),
        content: message == null ? null : Text(message),
        actions: [
          for (final action in actions)
            CupertinoDialogAction(
              isDefaultAction: action.isDefaultAction,
              isDestructiveAction: action.isDestructiveAction,
              onPressed: () => Navigator.pop(dialogContext, action.value),
              child: Text(action.label),
            ),
        ],
      ),
    );
  }

  final index = await _channel.invokeMethod<int>('showAlert', {
    'title': title,
    'message': message,
    'actions': [
      for (final action in actions)
        {
          'label': action.label,
          'isDefault': action.isDefaultAction,
          'isDestructive': action.isDestructiveAction,
        },
    ],
    'isDark': CupertinoTheme.brightnessOf(context) == Brightness.dark,
  });
  return index == null ? null : actions[index].value;
}
