import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:astrodaily/core/toast.dart';

void main() {
  Future<Toaster> pump(WidgetTester tester) async {
    late Toaster toaster;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (context, ref, _) {
        toaster = ref.watch(toasterProvider);
        return MaterialApp(scaffoldMessengerKey: toaster.messengerKey, home: const Scaffold(body: SizedBox()));
      }),
    ));
    return toaster;
  }

  testWidgets('success, error and info each show their message', (tester) async {
    final t = await pump(tester);
    t.success('Saved');
    await tester.pump();
    expect(find.text('Saved'), findsOneWidget);
    expect(find.byKey(const ValueKey('toast-success')), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

    t.error('Failed');
    await tester.pumpAndSettle();
    expect(find.text('Failed'), findsOneWidget);
    expect(find.byKey(const ValueKey('toast-error')), findsOneWidget);
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);

    t.info('FYI');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('toast-info')), findsOneWidget);
    expect(find.byIcon(Icons.info_rounded), findsOneWidget);
  });

  testWidgets('a new toast replaces the one on screen instead of queueing', (tester) async {
    final t = await pump(tester);
    t.success('First');
    await tester.pump();
    t.error('Second');
    await tester.pumpAndSettle();
    expect(find.text('First'), findsNothing);
    expect(find.text('Second'), findsOneWidget);
  });

  testWidgets('a toast goes away by itself', (tester) async {
    final t = await pump(tester);
    t.success('Saved');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500)); // slides in, then its timer starts
    expect(find.text('Saved'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('Saved'), findsNothing);
  });
}
