# تشفير الملفات النصية — Flutter Windows

هذا مشروع Flutter مستقل لتطبيق **تشفير الملفات النصية** بواجهة عربية RTL وألوان فانيلا وكحلي وأبيض.

## المتطلبات على Windows

ثبّت Flutter SDK، ثم ثبّت Visual Studio 2022 مع workload باسم **Desktop development with C++**. بعد ذلك تأكد من أن الأمرين التاليين يعملان في PowerShell:

```powershell
flutter doctor
flutter config --enable-windows-desktop
```

## فتح المشروع

افتح المجلد `text_vault` في Visual Studio أو Visual Studio Code. في Visual Studio اختر ملف الحل الذي ينشئه Flutter داخل مجلد `windows` بعد تنفيذ سكربت الإعداد.

## إنشاء نسخة Windows مع أيقونة التطبيق

من PowerShell داخل مجلد المشروع شغّل:

```powershell
Set-ExecutionPolicy -Scope Process Bypass
.\setup_windows.ps1
```

السكربت يقوم تلقائياً بـ:

1. توليد ملفات Windows الخاصة بـ Flutter وVisual Studio.
2. تثبيت حزم المشروع.
3. وضع أيقونة Text Vault في Windows Runner.
4. بناء النسخة النهائية داخل `build\windows\x64\runner\Release`.
5. إنشاء اختصار باسم **تشفير الملفات النصية** على سطح المكتب.

## تجربة التطبيق

اختر ملفاً نصياً، أدخل مفتاحاً من 4 أحرف أو أكثر، ثم اضغط **تشفير الملف الآن**. التطبيق يستخدم AES-GCM محلياً، ويحفظ ملفاً مشفراً بصيغة `.vault.txt`. لتجربة الاستعادة، اختر وضع **استعادة الملف** واستخدم المفتاح نفسه، ثم احفظ النص المستعاد.

الملفات لا تُرفع إلى خادم. مفتاح التشفير لا يُحفظ داخل التطبيق.
