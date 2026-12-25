import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'data/store.dart';
import 'data/fresh.dart';
import 'data/live.dart';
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
  reloadIfNewVersion();
  // على الأندرويد: البرنامج بيفتح نسخة الويب من السيرفر علشان التعديلات توصل لوحدها
  if (!kIsWeb &&
      defaultTargetPlatform == TargetPlatform.android &&
      !bool.fromEnvironment('NATIVE')) {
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
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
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
  Timer? _slowTimer;
  bool _slow = false; // الفتح طوّل: نقول للمستخدم ونديله زرار بدل ما الشعار يفضل واقف

  @override
  void initState() {
    super.initState();
    Store.i.load();
    _slowTimer = Timer(const Duration(seconds: 12), () {
      if (mounted && !Store.i.loaded) setState(() => _slow = true);
    });
  }

  @override
  void dispose() {
    _slowTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Store.i,
      builder: (context, _) {
        final s = Store.i;
        if (!s.loaded)
          return Scaffold(
            body: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Logo(size: 120),
                  if (s.offline)
                    const Padding(
                      padding: EdgeInsets.all(20),
                      child: Text(
                        'مفيش نت دلوقتي. افتح النت مرة واحدة علشان الجدول يتحفظ على الموبايل.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: C.muted),
                      ),
                    )
                  else if (_slow || s.openFailed)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Text(
                        'البرنامج مش قادر يوصل للسيرفر. جرّب تاني أو غيّر الشبكة. (${Live.stage})',
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: C.muted),
                      ),
                    ),
                  if (s.offline || _slow || s.openFailed)
                    const FilledButton(onPressed: reloadNow, child: Text('حاول تاني')),
                ],
              ),
            ),
          );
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
  Timer? _fresh;
  int tab = int.tryParse(Uri.base.queryParameters['tab'] ?? '') ?? 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _fresh = Timer.periodic(const Duration(minutes: 5), (_) => checkQuietly());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      checkForUpdate(context);
      Store.i.checkAttendance();
    });
  }

  @override
  void dispose() {
    _fresh?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      reloadIfNewVersion();
      Store.i.checkAttendance();
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = Store.i;
    final admin = s.me!.isAdmin;
    void bell() => setState(() => tab = 2);
    return ListenableBuilder(
      listenable: Listenable.merge([s, updateReady]),
      builder: (context, _) {
        final pages = [
          ScheduleScreen(key: ValueKey('sch${s.meId}'), onBell: bell),
          BookingScreen(
            key: ValueKey('bk${s.meId}${s.bookingMonth}'),
            onBell: bell,
          ),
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
        return Scaffold(
          body: updateReady.value
              ? Column(
                  children: [
                    Material(
                      color: C.gold,
                      child: InkWell(
                        onTap: reloadNow,
                        child: const SafeArea(
                          bottom: false,
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              vertical: 10,
                              horizontal: 14,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '✨ يوجد تحديث جديد، دوس هنا',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 15,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                    Expanded(
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        child: pages[tab],
                      ),
                    ),
                  ],
                )
              : pages[tab],
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              color: Colors.white,
              border: Border(top: BorderSide(color: C.line)),
            ),
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (s.offline)
                    Container(
                      width: double.infinity,
                      color: C.goldSoft,
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: const Text(
                        '📴 من غير نت · آخر نسخة محفوظة',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: C.wine, fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ),
                  Row(
                children: [
                  for (var i = 0; i < items.length; i++)
                    Expanded(
                      child: InkWell(
                        onTap: () => setState(() => tab = i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Text(
                                    items[i].$1,
                                    style: TextStyle(
                                      fontSize: 22,
                                      color: tab == i
                                          ? null
                                          : Colors.black.withValues(alpha: .5),
                                    ),
                                  ),
                                  if (i == 2 && s.unread > 0)
                                    PositionedDirectional(
                                      end: -8,
                                      top: -4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                        ),
                                        decoration: BoxDecoration(
                                          color: C.red,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Text(
                                          ar(s.unread),
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              Text(
                                items[i].$2,
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: tab == i
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: tab == i ? C.wine : C.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
