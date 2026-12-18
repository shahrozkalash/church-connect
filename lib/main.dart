import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:sqflite_sqlcipher/sqflite.dart';

part 'src/theme.dart';
part 'src/helpers.dart';
part 'src/security.dart';
part 'src/backup.dart';
part 'src/db.dart';
part 'src/widgets.dart';
part 'src/screens_home.dart';
part 'src/screens_people.dart';
part 'src/screens_ops.dart';
part 'src/screens_admin.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ChurchApp());
}

class ChurchApp extends StatelessWidget {
  const ChurchApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Church Connect',
        debugShowCheckedModeBanner: false,
        theme: churchTheme(),
        home: const AppGate(),
      );
}

/// Opens the database, then enforces the optional app lock:
/// - locked on cold start when a PIN is set (no dashboard flash behind it),
/// - re-locked after 60s in the background (never mid file-picker/share),
/// - a navy privacy cover replaces the UI while backgrounded, so the
///   recent-apps snapshot does not show records. FLAG_SECURE is deliberately
///   not set, so screenshots still work for support/testing.
class AppGate extends StatefulWidget {
  const AppGate({super.key});
  @override
  State<AppGate> createState() => _AppGateState();
}

class _AppGateState extends State<AppGate> with WidgetsBindingObserver {
  late Future<void> init;
  bool lockChecked = false;
  bool pinEnabled = false;
  bool locked = false;
  bool covered = false;
  DateTime? backgroundedAt;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    init = _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _start() async {
    await DB.instance.init();
    pinEnabled = await appPinManager().isSet();
    locked = pinEnabled;
    lockChecked = true;
  }

  void retry() => setState(() => init = _start());

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        backgroundedAt ??= DateTime.now();
        if (!covered && mounted) setState(() => covered = true);
      case AppLifecycleState.resumed:
        final relock = shouldRelock(
          pinEnabled: pinEnabled,
          backgroundedAt: backgroundedAt,
          now: DateTime.now(),
          externalFlowActive: ExternalFlow.active,
        );
        backgroundedAt = null;
        if (mounted) {
          setState(() {
            covered = false;
            if (relock) locked = true;
          });
        }
        // The PIN may have been enabled/disabled in Settings meanwhile.
        appPinManager().isSet().then((enabled) {
          if (mounted) setState(() => pinEnabled = enabled);
        });
      case AppLifecycleState.detached:
        break;
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
        future: init,
        builder: (context, snap) {
          if (snap.hasError) {
            return Scaffold(
              body: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    const IconSquare(Icons.error_outline, size: 56),
                    const SizedBox(height: 16),
                    Text('Database could not be opened.\n${snap.error}',
                        textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                        onPressed: retry, child: const Text('Try again')),
                  ]),
                ),
              ),
            );
          }
          if (snap.connectionState != ConnectionState.done || !lockChecked) {
            return const Scaffold(
              backgroundColor: CC.navyDeep,
              body: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Icon(Icons.church, color: CC.gold, size: 52),
                  SizedBox(height: 18),
                  CircularProgressIndicator(color: CC.gold),
                ]),
              ),
            );
          }
          if (locked) {
            return LockScreen(
              verify: (pin) => appPinManager().check(pin),
              onUnlocked: () => setState(() => locked = false),
            );
          }
          return Stack(children: [
            const HomeShell(),
            if (covered)
              const Positioned.fill(
                child: ColoredBox(
                  color: CC.navyDeep,
                  child: Center(
                      child: Icon(Icons.church, color: CC.gold, size: 52)),
                ),
              ),
          ]);
        },
      );
}

// ---------------------------------------------------------------------------
// Shell: five destinations. Families/Events/Visitors/Departments/Pastoral/
// Reports/Settings live one tap away in More (and on the dashboard).
// ---------------------------------------------------------------------------

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      Dashboard(onNavigate: (i) => setState(() => tab = i)),
      const MembersPage(),
      const AttendancePage(),
      const DonationsPage(),
      const MorePage(),
    ];
    return Scaffold(
      body: SafeArea(
          bottom: false, child: IndexedStack(index: tab, children: pages)),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: CC.border)),
        ),
        child: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.people_outline),
                selectedIcon: Icon(Icons.people),
                label: 'Members'),
            NavigationDestination(
                icon: Icon(Icons.fact_check_outlined),
                selectedIcon: Icon(Icons.fact_check),
                label: 'Attendance'),
            NavigationDestination(
                icon: Icon(Icons.volunteer_activism_outlined),
                selectedIcon: Icon(Icons.volunteer_activism),
                label: 'Giving'),
            NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view),
                label: 'More'),
          ],
        ),
      ),
    );
  }
}
