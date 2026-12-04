import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/store.dart';
import 'data/updater.dart';
import 'shell.dart';
import 'screens/booking.dart';
import 'screens/login.dart';
import 'screens/others.dart';
import 'screens/schedule.dart';
import 'theme.dart';
import 'models.dart';
import 'widgets/common.dart';

void main() {
  // على الأندرويد: البرنامج بيفتح نسخة الويب من السيرفر علشان التعديلات توصل لوحدها
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android && !bool.fromEnvironment('NATIVE')) {
    runApp(const ShellApp());
  } else {
    runApp(const App());
  }
}

class App extends StatelessWidget {
  const App({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'شمامسة مارجرجس الظاهر',
      debugShowCheckedModeBanner: false,
      theme: appTheme(),
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: const [GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
      home: const Root(),
    );
  }
}

class Root extends StatefulWidget {
  const Root({super.key});
  @override
  State<Root> createState() => _RootState();
}

class _RootState extends State<Root> {
  @override
  void initState() {
    super.initState();
    Store.i.load();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        if (!s.loaded) return const Scaffold(body: Center(child: Logo(size: 120)));
        switch (s.step) {
          case AuthStep.register:
            return const RegisterScreen();
          case AuthStep.pending:
            return const PendingScreen();
          case AuthStep.home:
            return const Home();
          default:
            return const LoginScreen();
        }
      },
    );
  }
}

class Home extends StatefulWidget {
  const Home({super.key});
  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> with WidgetsBindingObserver {
  int tab = int.tryParse(Uri.base.queryParameters['tab'] ?? '') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkForUpdate(context);
      Store.i.checkAttendance();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) Store.i.checkAttendance();
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final admin = s.me!.isAdmin;
    void bell() => setState(() => tab = 2);
    final pages = [
      ScheduleScreen(key: ValueKey('sch${s.meId}'), onBell: bell),
      BookingScreen(key: ValueKey('bk${s.meId}${s.bookingMonth}'), onBell: bell),
      const NotesScreen(),
      if (admin) AdminScreen(onBell: bell),
      AccountScreen(onBell: bell),
    ];
    final items = [
      ('📅', 'الجدول'),
      ('✍️', 'الحجز'),
      ('🔔', 'الإشعارات'),
      if (admin) ('🛡️', 'الإدارة'),
      ('👤', 'حسابي'),
    ];
    if (tab >= pages.length) tab = 0;
    return ListenableBuilder(listenable: s, builder: (context, _) => Scaffold(
      body: pages[tab],
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
        child: SafeArea(
          child: Row(children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: InkWell(
                  onTap: () => setState(() => tab = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Stack(clipBehavior: Clip.none, children: [
                        Text(items[i].$1, style: TextStyle(fontSize: 22, color: tab == i ? null : Colors.black.withValues(alpha: .5))),
                        if (i == 2 && s.unread > 0)
                          PositionedDirectional(
                            end: -8,
                            top: -4,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 5),
                              decoration: BoxDecoration(color: C.red, borderRadius: BorderRadius.circular(8)),
                              child: Text(ar(s.unread), style: const TextStyle(color: Colors.white, fontSize: 10.5, fontWeight: FontWeight.w800)),
                            ),
                          ),
                      ]),
                      Text(items[i].$2,
                          style: TextStyle(
                              fontSize: 12.5, fontWeight: tab == i ? FontWeight.w800 : FontWeight.w500, color: tab == i ? C.wine : C.muted)),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    ));
  }
}
