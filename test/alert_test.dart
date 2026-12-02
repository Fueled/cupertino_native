import 'package:cupertino_native/cupertino_native.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ios = TargetPlatformVariant.only(TargetPlatform.iOS);
  const channel = MethodChannel('cupertino_native');

  const confirmActions = [
    CNAlertAction(label: 'Cancel', value: false, isDefaultAction: true),
    CNAlertAction(label: 'Delete', value: true, isDestructiveAction: true),
  ];

  late List<MethodCall> calls;

  /// Records every call on the plugin channel and answers with [reply].
  void mockChannel(WidgetTester tester, Object? Function(MethodCall) reply) {
    calls = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
      call,
    ) async {
      calls.add(call);
      return reply(call);
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
  }

  /// Pumps an app and returns a context inside it.
  Future<BuildContext> pumpApp(
    WidgetTester tester, {
    Brightness brightness = Brightness.light,
  }) async {
    late BuildContext context;
    await tester.pumpWidget(
      CupertinoApp(
        theme: CupertinoThemeData(brightness: brightness),
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    return context;
  }

  testWidgets('sends title, message and actions', (tester) async {
    mockChannel(tester, (_) => null);
    final context = await pumpApp(tester);

    final future = showCNAlert(
      context,
      title: 'Delete item?',
      message: 'This can’t be undone.',
      actions: confirmActions,
    );
    await tester.pump();
    await future;

    expect(calls, hasLength(1));
    expect(calls.single.method, 'showAlert');
    expect(calls.single.arguments, {
      'title': 'Delete item?',
      'message': 'This can’t be undone.',
      'actions': [
        {'label': 'Cancel', 'isDefault': true, 'isDestructive': false},
        {'label': 'Delete', 'isDefault': false, 'isDestructive': true},
      ],
      'isDark': false,
    });
  }, variant: ios);

  testWidgets('null title and message are still sent', (tester) async {
    mockChannel(tester, (_) => null);
    final context = await pumpApp(tester);

    final future = showCNAlert(context, actions: confirmActions);
    await tester.pump();
    await future;

    final args = calls.single.arguments as Map;
    expect(args.containsKey('title'), isTrue);
    expect(args.containsKey('message'), isTrue);
    expect(args['title'], isNull);
    expect(args['message'], isNull);
  }, variant: ios);

  testWidgets('returns the value of the tapped index', (tester) async {
    mockChannel(tester, (_) => 1);
    final context = await pumpApp(tester);

    final future = showCNAlert(context, actions: confirmActions);
    await tester.pump();

    expect(await future, isTrue);
  }, variant: ios);

  testWidgets('returns null when native replies null', (tester) async {
    mockChannel(tester, (_) => null);
    final context = await pumpApp(tester);

    final future = showCNAlert(context, actions: confirmActions);
    await tester.pump();

    expect(await future, isNull);
  }, variant: ios);

  testWidgets('sends isDark from the theme', (tester) async {
    mockChannel(tester, (_) => null);
    final context = await pumpApp(tester, brightness: Brightness.dark);

    final future = showCNAlert(context, actions: confirmActions);
    await tester.pump();
    await future;

    expect((calls.single.arguments as Map)['isDark'], isTrue);
  }, variant: ios);

  testWidgets('concurrent alerts resolve independently', (tester) async {
    var count = 0;
    mockChannel(tester, (_) => count++ == 0 ? 0 : 1);
    final context = await pumpApp(tester);
    const actions = [
      CNAlertAction(label: 'A', value: 'a'),
      CNAlertAction(label: 'D', value: 'd'),
    ];

    final first = showCNAlert(context, actions: actions);
    final second = showCNAlert(context, actions: actions);
    await tester.pump();

    expect(await first, 'a');
    expect(await second, 'd');
  }, variant: ios);

  testWidgets('more than one default action asserts', (tester) async {
    mockChannel(tester, (_) => null);
    final context = await pumpApp(tester);

    expect(
      () => showCNAlert(
        context,
        actions: const [
          CNAlertAction(label: 'A', isDefaultAction: true),
          CNAlertAction(label: 'B', isDefaultAction: true),
        ],
      ),
      throwsAssertionError,
    );
    expect(calls, isEmpty);
  }, variant: ios);

  testWidgets('empty actions asserts', (tester) async {
    mockChannel(tester, (_) => null);
    final context = await pumpApp(tester);

    expect(
      () => showCNAlert<void>(context, title: 'Hi', actions: const []),
      throwsAssertionError,
    );
    expect(calls, isEmpty);
  }, variant: ios);
}
