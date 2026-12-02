import 'package:flutter/cupertino.dart';
import 'package:cupertino_native/cupertino_native.dart';

class AlertDemoPage extends StatefulWidget {
  const AlertDemoPage({super.key});

  @override
  State<AlertDemoPage> createState() => _AlertDemoPageState();
}

class _AlertDemoPageState extends State<AlertDemoPage> {
  String _result = '–';

  void _show(Object? value) => setState(() => _result = '$value');

  Future<void> _simple() async {
    _show(
      await showCNAlert<String>(
        context,
        title: 'Update available',
        message: 'A new version is ready to install.',
        actions: const [CNAlertAction(label: 'OK', value: 'ok')],
      ),
    );
  }

  Future<void> _confirmDelete() async {
    _show(
      await showCNAlert<bool>(
        context,
        title: 'Delete item?',
        message: 'This can’t be undone.',
        actions: const [
          CNAlertAction(label: 'Cancel', value: false),
          // Default deliberately second: macOS reorders buttons to put the
          // default first, and the returned value must still match.
          CNAlertAction(
            label: 'Delete',
            value: true,
            isDefaultAction: true,
            isDestructiveAction: true,
          ),
        ],
      ),
    );
  }

  Future<void> _messageOnly() async {
    _show(
      await showCNAlert<String>(
        context,
        message: 'Saved to your library.',
        actions: const [CNAlertAction(label: 'Done', value: 'done')],
      ),
    );
  }

  Future<void> _twoAlerts() async {
    const actions = [CNAlertAction(label: 'OK', value: 'ok')];
    final first = showCNAlert<String>(
      context,
      title: 'First',
      actions: actions,
    );
    final second = showCNAlert<String>(
      context,
      title: 'Second',
      actions: actions,
    );
    _show('first: ${await first}, second: ${await second}');
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(middle: Text('Alert')),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 16.0),
          physics: const AlwaysScrollableScrollPhysics(),
          children: [
            CupertinoButton(onPressed: _simple, child: Text('Simple alert')),
            CupertinoButton(
              onPressed: _confirmDelete,
              child: Text('Confirm delete'),
            ),
            CupertinoButton(
              onPressed: _messageOnly,
              child: Text('Message only'),
            ),
            CupertinoButton(onPressed: _twoAlerts, child: Text('Two alerts')),
            const SizedBox(height: 24),
            Center(child: Text('Result: $_result')),
          ],
        ),
      ),
    );
  }
}
