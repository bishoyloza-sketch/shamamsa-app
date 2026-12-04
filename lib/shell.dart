import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

import 'data/updater.dart';
import 'theme.dart';
import 'widgets/common.dart';

/// برنامج الأندرويد = غلاف بيفتح نسخة الويب من السيرفر.
/// كده أي تعديل في الشاشات أو الشغل بيوصل الموبايلات لوحده أول ما ينزل على السيرفر،
/// والـ APK بيتغير بس لو اتغيرت حاجة في الغلاف نفسه (الأيقونة، الاسم، الصلاحيات).
const appUrl = 'https://shamamsa-zaher.web.app/';

class ShellApp extends StatelessWidget {
  const ShellApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'شمامسة مارجرجس الظاهر',
        debugShowCheckedModeBanner: false,
        theme: appTheme(),
        home: const Directionality(textDirection: TextDirection.rtl, child: _Shell()),
      );
}

class _Shell extends StatefulWidget {
  const _Shell();
  @override
  State<_Shell> createState() => _ShellState();
}

class _ShellState extends State<_Shell> {
  late final WebViewController _c;
  bool _loading = true;
  bool _error = false;

  @override
  void initState() {
    super.initState();
    _c = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(C.paper)
      ..setNavigationDelegate(NavigationDelegate(
        onPageFinished: (_) => mounted ? setState(() => _loading = false) : null,
        onWebResourceError: (e) {
          if (e.isForMainFrame ?? true) setState(() => _error = true);
        },
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u != null && u.scheme.startsWith('http') && !u.host.endsWith('shamamsa-zaher.web.app') && !u.host.endsWith('firebaseapp.com')) {
            launchUrl(u, mode: LaunchMode.externalApplication);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadRequest(Uri.parse(appUrl));
    final p = _c.platform;
    if (p is AndroidWebViewController) {
      p.setGeolocationEnabled(true);
      p.setGeolocationPermissionsPromptCallbacks(
        onShowPrompt: (req) async => GeolocationPermissionsResponse(allow: await _locationOk(), retain: true),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => checkForUpdate(context));
  }

  Future<bool> _locationOk() async {
    try {
      if (!await Geolocator.isLocationServiceEnabled()) return false;
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
      return p == LocationPermission.always || p == LocationPermission.whileInUse;
    } catch (_) {
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _c.canGoBack()) {
          _c.goBack();
        } else {
          SystemNavigator.pop();
        }
      },
      child: Scaffold(
        backgroundColor: C.paper,
        body: SafeArea(
          child: Stack(children: [
            WebViewWidget(controller: _c),
            if (_loading && !_error) Container(color: C.paper, alignment: Alignment.center, child: const Logo(size: 120)),
            if (_error)
              Container(
                color: C.paper,
                alignment: Alignment.center,
                padding: const EdgeInsets.all(30),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Logo(size: 100),
                  const SizedBox(height: 18),
                  const Text('مفيش نت دلوقتي', style: TextStyle(color: C.wine, fontWeight: FontWeight.w800, fontSize: 18)),
                  const SizedBox(height: 6),
                  const Text('اتأكد إن النت شغال ودوس «حاول تاني».', textAlign: TextAlign.center, style: TextStyle(color: C.muted)),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      setState(() {
                        _error = false;
                        _loading = true;
                      });
                      _c.loadRequest(Uri.parse(appUrl));
                    },
                    child: const Text('حاول تاني'),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
