#!/bin/bash
# بناء ونشر نسخة الويب (اللي البرنامج على الموبايل بيفتحها). كل نشر بياخد رقم جديد، والبرنامج المفتوح بيعيد التحميل لوحده.
set -e
cd "$(dirname "$0")"
export PATH=/opt/flutter/bin:$PATH
STAMP=$(date +%s)
flutter build web --release --no-web-resources-cdn --dart-define=STAMP=$STAMP
echo -n $STAMP > build/web/stamp.txt
firebase deploy --only hosting --project shamamsa-zaher
