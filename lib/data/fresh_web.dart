import 'dart:js_interop';

import 'package:flutter/foundation.dart';
import 'package:web/web.dart' as web;

/// رقم النسخة اللي اتبنت (بيتحط وقت البناء) ونفس الرقم بيتكتب في stamp.txt على السيرفر
const _stamp = String.fromEnvironment('STAMP');

/// بيبقى true لما يكون فيه نسخة أحدث على السيرفر (علشان نظهر زرار «يوجد تحديث»)
final updateReady = ValueNotifier<bool>(false);

Future<String?> _live() async {
  try {
    final res = await web.window
        .fetch('/stamp.txt?t=${DateTime.now().millisecondsSinceEpoch}'.toJS, web.RequestInit(cache: 'no-store'))
        .toDart;
    if (!res.ok) return null;
    final v = (await res.text().toDart).toDart.trim();
    return v.isEmpty ? null : v;
  } catch (_) {
    return null;
  }
}

void reloadNow() => web.window.location.reload();

/// في بعض الموبايلات قاعدة البيانات المحلية (بتاعة الشغل من غير نت) بتعلّق والبرنامج مابيفتحش.
/// ساعتها بنقفلها ٣ أيام ونفتح من السيرفر على طول.
const _dbOffKey = 'localDbOffAt';
const _dbOffFor = Duration(days: 3);

bool localDbOff() {
  try {
    final at = int.tryParse(web.window.localStorage.getItem(_dbOffKey) ?? '');
    return at != null && DateTime.now().millisecondsSinceEpoch - at < _dbOffFor.inMilliseconds;
  } catch (_) {
    return false;
  }
}

void localDbFailed() {
  try {
    web.window.localStorage.setItem(_dbOffKey, '${DateTime.now().millisecondsSinceEpoch}');
  } catch (_) {
    return; // من غير تخزين مانعيدش التحميل، علشان مايلفّش على نفسه
  }
  reloadNow();
}

/// وقت فتح البرنامج أو الرجوع له: لو فيه نسخة أحدث، بيعيد التحميل لوحده
Future<void> reloadIfNewVersion() async {
  if (_stamp.isEmpty) return;
  final live = await _live();
  if (live == null || live == _stamp) return;
  // مرة واحدة بس لكل نسخة، علشان لو حاجة اتكيشت ما يفضلش يعيد التحميل على طول
  final ss = web.window.sessionStorage;
  if (ss.getItem('reloadedFor') == live) {
    updateReady.value = true;
    return;
  }
  ss.setItem('reloadedFor', live);
  reloadNow();
}

/// والبرنامج مفتوح: بيشيك كل شوية ويظهر زرار «يوجد تحديث» من غير ما يقاطع حد
Future<void> checkQuietly() async {
  if (_stamp.isEmpty) return;
  final live = await _live();
  if (live != null && live != _stamp) updateReady.value = true;
}
