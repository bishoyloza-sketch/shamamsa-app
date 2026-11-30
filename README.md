# شمامسة مارجرجس الظاهر

تطبيق جدول خدمة الشمامسة (Flutter + Firebase). نفس الكود بيطلع منه تطبيق أندرويد والموقع (وآيفون بعدين).

- الموقع: https://shamamsa-zaher.web.app
- APK: بيتبني لوحده من GitHub Actions مع كل تحديث (Actions ← Android APK ← Artifacts).
- النسخة التجريبية من غير Firebase: `flutter run --dart-define=DEMO=true`
- رفع الموقع: `flutter build web --release --no-web-resources-cdn && firebase deploy --only hosting`
