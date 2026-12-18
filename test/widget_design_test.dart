import 'package:church_member_manager/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('lock screen blocks all record content and rejects a wrong PIN',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    var unlocked = false;
    await tester.pumpWidget(MaterialApp(
      theme: churchTheme(),
      home: LockScreen(
        verify: (pin) async => pin == '2468'
            ? const PinCheckResult(PinCheck.ok)
            : const PinCheckResult(PinCheck.wrong),
        onUnlocked: () => unlocked = true,
      ),
    ));
    expect(find.text('Enter your app PIN'), findsOneWidget);
    // No record content behind the lock.
    expect(find.text('Members'), findsNothing);
    expect(find.text('Giving'), findsNothing);
    expect(find.byType(NavigationBar), findsNothing);

    for (final d in ['1', '1', '1', '1']) {
      await tester.ensureVisible(find.text(d));
      await tester.pumpAndSettle();
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Unlock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(unlocked, isFalse);
    expect(find.text('Incorrect PIN. Try again.'), findsOneWidget);

    for (final d in ['2', '4', '6', '8']) {
      await tester.ensureVisible(find.text(d));
      await tester.pumpAndSettle();
      await tester.tap(find.text(d));
      await tester.pump();
    }
    await tester.ensureVisible(find.text('Unlock'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(unlocked, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'core design widgets render without overflow at phone size, large text',
      (tester) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: churchTheme(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(1.3)),
        child: child!,
      ),
      home: Scaffold(
        body: ListView(children: [
          const PageHeader(
            eyebrow: 'Directory',
            title: 'Members',
            subtitle: 'Search, add and update member records.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: GridView.count(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.5,
              children: const [
                StatTile(
                    label: 'Members (128 active)',
                    value: '140',
                    icon: Icons.people_alt_outlined),
                StatTile(
                    label: 'Visitors registered',
                    value: '12',
                    icon: Icons.person_search),
              ],
            ),
          ),
          const Padding(
            padding: EdgeInsets.all(18),
            child: MenuTile(
              icon: Icons.shield_outlined,
              title: 'Settings, backup & app lock',
              subtitle:
                  'Portable password backup, app PIN, pastoral PIN, export',
              onTap: _noop,
            ),
          ),
          const SizedBox(
              height: 320,
              child: EmptyState('No members yet', 'Add your first member.',
                  Icons.people_outline)),
        ]),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Members'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('home shell shows the five destinations', (tester) async {
    tester.view.physicalSize = const Size(412, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(MaterialApp(theme: churchTheme(), home: const HomeShell()));
    await tester.pump();
    for (final label in ['Home', 'Members', 'Attendance', 'Giving', 'More']) {
      expect(find.text(label), findsWidgets);
    }
    expect(tester.takeException(), isNull);
  });
}

void _noop() {}
