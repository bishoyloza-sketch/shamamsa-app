import 'package:flutter/foundation.dart';

/// على الموبايل (غير الويب) مفيش حاجة تتعمل
final updateReady = ValueNotifier<bool>(false);
Future<void> reloadIfNewVersion() async {}
Future<void> checkQuietly() async {}
void reloadNow() {}
bool localDbOff() => false;
void localDbFailed() {}
