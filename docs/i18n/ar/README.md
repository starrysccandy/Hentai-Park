[한국어](../../../README.md) · [简体中文](../zh-Hans/README.md) · [繁體中文](../zh-Hant/README.md) · [日本語](../ja/README.md) · [English](../en/README.md) · [Español](../es/README.md) · [Русский](../ru/README.md) · [العربية](README.md)

<div dir="rtl">

> **اختر الإصدار** · [Park Swift لأجهزة iPhone وiPad وMac](https://github.com/starrysccandy/Hentai-Park/blob/preview/ko-native/README.md#install-swift) (`preview/ko-native`) · [إصدار Flutter السابق لنظامي iOS وAndroid](#install-source) (`main`)
>
> يُبنى الإصداران من الشيفرة المصدرية. لتثبيت التطبيقين معًا على iOS، استخدم معرّف حزمة مختلفًا لكل تطبيق. تقود روابط التنزيل إلى إصدارات المشروع الأصلي.
>
> تُصان النسختان في فرعين منفصلين. إصلاح تشغيل YAS موجود في فرع Park Swift، وقد جرى التحقق من التشغيل على iPhone بالإصدار ذي رقم البناء 107. [التعديل `9b967e0`](https://github.com/starrysccandy/Hentai-Park/commit/9b967e002541f58bd3ab642f159c65b8ad6261f5)

<p align="center"><img src="../../images/banner.svg" alt="HentaiPark · 18+" width="100%"></p>

<p align="center"><strong>عميل يجمع محتوى البالغين. اكتشف واقرأ وشاهد واحفظ في مكان واحد.</strong></p>

<p align="center">تصفح الدوجينشي وأنمي البالغين وJAV ومعارض الصور والفيديو والروايات والألعاب، ثم تابع من حيث توقفت.</p>

<p align="center">
  <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest"><img src="https://img.shields.io/github/v/release/twobirdsfly/Hentai-Park?label=Upstream&amp;color=C96442" alt="تنزيل النسخة الأصلية"></a>
  <img src="https://img.shields.io/badge/18%2B-Adult_content-C96442" alt="18+">
  <img src="https://img.shields.io/badge/Android_7.0%2B-333333" alt="Android 7.0+">
</p>

<p align="center"><a href="#build-92">ما الجديد</a> · <a href="#install-source">التثبيت من الشفرة المصدرية</a> · <a href="https://github.com/twobirdsfly/Hentai-Park/releases/latest">تنزيل النسخة الأصلية</a> · <a href="#screenshots">عرض المنتج</a> · <a href="#features">المزايا</a> · <a href="#faq">الأسئلة</a> · <a href="https://github.com/starrysccandy/Hentai-Park/issues">الإبلاغ</a></p>

> **18+** للبالغين فقط حيث يسمح القانون المحلي. يأتي المحتوى من مواقع خارجية؛ لا يستضيف HentaiPark محتوى المواقع الأصلية.

<a id="build-92"></a>

## تغييرات إصدار starrysccandy · البناء 92 لنظام iOS

يعتمد هذا الإصدار على [HentaiPark v0.15.6](https://github.com/twobirdsfly/Hentai-Park/tree/v0.15.6). **تؤدي روابط التنزيل إلى إصدارات المشروع الأصلي.** [التثبيت من الشفرة المصدرية](#install-source)

- **المواقع المفضلة**. افتح «استكشاف ← كل المواقع ← عرض الكل» واضغط على ☆ بجانب اسم الموقع. تظهر الاختصارات بترتيب إضافتها. اضغط على الاسم لفتح الموقع أو على ★ لإزالته من المفضلة.
- يعرض **Hitomi.la** الأعمال باللغة الكورية افتراضيًا في قائمتي الأعمال الرائجة والحديثة. اضغط على ↖ بجانب اقتراح البحث لإضافة وسم آخر، أو اختر عدة وسوم من تفاصيل العمل. تتضمن النتائج جميع الوسوم التي حددتها.
- أضفنا **YAS وYDC**. عندما يكتشف YAS مقطع فيديو، يعرض متصفح التطبيق المشغّل وحده. يدعم YDC البحث والفرز وتشغيل الفيديو بصيغتي HLS وMP4.
- **تحديث الإضافات**. يطلب التطبيق تأكيد حذف الإضافات الرسمية التي توقف توزيعها عند البحث عن التحديثات يدويًا فقط. لم يعد هذا الطلب يظهر عند فتح التطبيق أو العودة إليه.
- **التوافق مع iOS**. أصلحنا خطأ في البناء باستخدام Xcode 27.1 ومشكلة في التحقق من البيانات عندما يُرجع WebKit رقم إصدار واجهة الإضافة أو حجم المورد كعدد بفاصلة عائمة.

<a id="install-source"></a>

## التثبيت من الشفرة المصدرية

[macOS · Web](#build-macos) · [iOS · IPA](#build-ios) · [Android · APK](#build-android) · [Windows · EXE / ZIP](#build-windows)

استنسخ هذا المستودع مرة واحدة باستخدام Git. إذا كانت لديك نسخة، فنفّذ أوامر منصتك من المجلد الذي يحتوي على `pubspec.yaml`. يستخدم Windows والويب تطبيقين مستقلين وقد تختلف ميزاتهما عن تطبيق Flutter.

```sh
git clone --branch main --single-branch https://github.com/starrysccandy/Hentai-Park.git Hentai-Park-Flutter
cd Hentai-Park-Flutter
```

<a id="build-macos"></a>

### macOS · Web

يوفر فرع `main` نسخة الويب على Mac. اختر Park Swift لتشغيل تطبيق Mac الأصلي. استخدم **Node.js 24.x بدءًا من 24.22.3** و**pnpm 10.33.2**. لا يدعم بناء الويب الإصدار 26 من Node.js.

```sh
pnpm --dir clients/web install --frozen-lockfile
pnpm --dir clients/web build
pnpm --dir clients/web --filter @hentai-park/browser-worker exec playwright install chromium
pnpm --dir clients/web start
```

أبقِ الطرفية مفتوحة وانتقل إلى `http://127.0.0.1:8787` على جهاز Mac نفسه. اضغط على `Ctrl+C` للإيقاف. في المرة التالية يكفي تشغيل `pnpm --dir clients/web start`. تُحفظ البيانات في `clients/web/data/`.

<a id="build-ios"></a>

### بناء هذا الإصدار لنظام iOS على جهاز Mac

ثبّت Git و[Flutter وأدوات تطوير iOS](https://docs.flutter.dev/platform-integration/ios/setup) وPython 3 وNode.js على جهاز Mac. اختبرنا البناء 92 باستخدام Flutter 3.47.7 وXcode 27.1 وCocoaPods 1.17.0 وNode.js 26. شغّل `flutter doctor -v` للتحقق من إعدادات Xcode وCocoaPods.

```sh
flutter pub get
flutter build ios --release --no-codesign --build-number=92 --no-pub
IOS_SIGNED=false node tools/platform_build.mjs package ios arm64
(cd test/distribution && shasum -a 256 -c *.ipa.sha256)
```

ستجد **ملف IPA غير الموقّع** وملف التحقق SHA-256 في `test/distribution/`. يعرض الأمر الأخير `OK` عند تطابق القيمة. يأخذ اسم الملف الرقم `87` من `pubspec.yaml`، ورقم البناء داخل التطبيق الناتج عن هذه الأوامر هو `92`.

**وقّع ملف IPA قبل تثبيته على الجهاز.** للتشغيل من الشفرة المصدرية، افتح Xcode باستخدام `open ios/Runner.xcworkspace` وراجع Team وBundle Identifier في [إعدادات توقيع Runner](https://docs.flutter.dev/deployment/ios)، ثم اختر الجهاز المتصل وشغّل التطبيق.

[تفاصيل البناء وإنشاء الحزمة](../../DEVELOPMENT.md#ios-构建)

<a id="build-android"></a>

### Android 7.0+ · APK

اتبع [دليل إعداد Android](https://docs.flutter.dev/platform-integration/android/setup) لتثبيت Flutter 3.47.7 وJDK 17 وAndroid SDK 36 وPlatform-Tools. أضف `adb` إلى PATH. فعّل تصحيح أخطاء USB على الهاتف ووصّله واسمح للكمبيوتر بالوصول إليه.

```sh
flutter pub get
flutter build apk --debug
adb install -r build/app/outputs/flutter-apk/app-debug.apk
```

يثبّت الأمر الأخير ملف APK التجريبي على الجهاز المتصل. إذا اختلف مفتاح توقيع التطبيق المثبّت، فانسخ بياناتك احتياطيًا قبل إزالته. لإنشاء [ملف APK للإصدار النهائي](https://docs.flutter.dev/deployment/android)، اضبط مفتاح توقيعك في `android/key.properties`.

<a id="build-windows"></a>

### Windows 10 / 11 · x64 / ARM64

.NET 10 SDK · Windows SDK 10.0.19041.0+ · Node.js 22+ · WebView2 Evergreen Runtime · Inno Setup 6 (EXE)

شغّل الأمر في PowerShell على Windows. إذا كان جهازك يعمل بمعمارية ARM64 فاستخدم `arm64` مكان `x64`.

```powershell
node clients/windows/scripts/package-release.mjs package x64
```

من مجلد `test/distribution/` شغّل ملف `.exe` الذي يحتوي اسمه على `-setup`. للنسخة المحمولة، فكّ ضغط ملف ZIP الذي يحتوي اسمه على `-portable` بالكامل وافتح `HentaiPark.exe`. إذا كنت تريد ملف ZIP فقط، فتجاوز تثبيت Inno Setup وأضف `--skip-installer` إلى نهاية الأمر.

## تنزيلات المشروع الأصلي والمنصات المدعومة

**[تنزيل النسخة المعدّلة](https://github.com/starrysccandy/Hentai-Park/blob/main/README.md#download)**

**[تنزيل النسخة الأصلية](https://github.com/twobirdsfly/Hentai-Park/releases/latest)**

**نوصي بتطبيق هواتف Android للاستخدام اليومي.** هواتف Android هي الأجهزة الوحيدة التي اختُبرت عليها الوظائف وطريقة عرض الواجهة وتجربة التفاعل على أجهزة فعلية. لا تزال بعض ميزات Android غير متاحة في إصداري Windows وiOS.

- **Android 7.0+** — تستخدم معظم هواتف Android وأجهزته اللوحية إصدار `arm64-v8a`.
- على Windows، اختر المثبّت أو ملف ZIP المحمول المتوافق مع معمارية جهازك، x64 أو ARM64.
- يتطلب التطبيق iOS 15 أو أحدث. يجب توقيع ملفات IPA قبل تثبيتها؛ راجع [اختلافات المنصات](PLATFORMS.md#ios).
- إصدار الويب مخصّص حاليًا للعرض والتجربة فقط، ولا نوصي بالاعتماد عليه كتطبيق أساسي للاستخدام اليومي. يمكنك [استضافته على خادمك](../../../clients/web/DEPLOYMENT.md) لمستخدم واحد. يتطلب الوصول عن بُعد HTTPS وبيانات اعتماد الخادم. لا تتزامن البيانات تلقائيًا بين التطبيقات.

[المنصات والتثبيت](PLATFORMS.md)

<a id="screenshots"></a>

## عرض المنتج

https://github.com/user-attachments/assets/d648927a-e4d6-48e8-b8c0-b77349ffd607

## البدء

1. من «استكشاف»، اختر فئة وموقعاً أو ابحث بالعمل أو الوسم أو الرابط أو الرمز.
2. افتح العمل للقراءة أو المشاهدة. أضفه إلى «المفضلة» أو نزله للاستخدام دون اتصال.
3. تابع من الرئيسية ← متابعة ← الكل، وراجع الفصول الجديدة في المفضلة ← التحديثات.

عند الحاجة، اضبط تسجيل الدخول في المزيد ← المواقع والوكيل في المزيد ← الشبكة.

<a id="features"></a>

## المزايا

| الميزة | ما توفره |
| --- | --- |
| الاكتشاف والبحث | تصفية حسب المحتوى ثنائي وثلاثي الأبعاد ونوع الوسائط؛ بحث عبر المواقع وفتح الأعمال بالرابط أو الرمز. |
| القراءة والمشاهدة | مقالات مصورة عن القيل والقال وفيديو؛ تمرير القصص المصورة وتقليب الصفحات والعرض المزدوج؛ حلقات الفيديو والسرعة والاستئناف؛ علامات الروايات والملاحظات والقراءة الصوتية. |
| المفضلة والتحديثات | تنظيم المجموعات وحفظ التقدم ومراجعة الفصول الجديدة والاشتراك في المؤلفين والقنوات والكلمات المفتاحية. |
| ألعاب عبر الإنترنت | العب ألعاب المتصفح دون تثبيت، مع ملء الشاشة وأزرار افتراضية اختيارية. |
| دون اتصال والتصدير | تنزيل القصص والفيديو والصوت والروايات والمنشورات ومرفقات المقالات وموارد الألعاب؛ استيراد وتصدير CBZ وتصدير فصول المعارض المكتملة بصيغة PDF. |
| التصنيفات والبحث بالصورة | تصفح قوائم الدوجينشي والأنمي وJAV أو العثور على أعمال محتملة باستخدام صورة. |
| معلومات الأعمال | تصفح معلومات الأعمال وابحث فيها وصَفِّها، وافتح تفاصيل التصنيفات في الموقع الأصلي واختر مواقع التفاصيل والبحث. |
| التعليقات والدردشة | قراءة تعليقات المواقع المدعومة وردودها وصورها، وعرض الدردشة في البث المدعوم. |
| الترجمة والتصفية | ترجمة العناوين وأسماء الفصول والأوصاف والوسوم والتعليقات والنصوص والترجمات النصية والدردشة المباشرة، مع أولوية قاموس اللغة الحالية. إخفاء المحتوى حسب الوسوم. |
| الخصوصية والنسخ الاحتياطي | قفل التطبيق والتصفح الخفي وتمويه الأغلفة ومنع اللقطات على المنصات المدعومة؛ نسخ المفضلة والتقدم والاشتراكات والإعدادات. |

## المواقع والخدمات المدعومة

[عرض جميع المواقع والتصنيفات وخدمات البحث العكسي عن الصور](SITES.md)

ينشر مؤلفو **إضافات الجهات الخارجية** إضافاتهم ويتولون صيانتها بصورة مستقلة. تُذكر المستودعات الموصى بها في هذا الدليل للاستئناس فقط. قبل تثبيت أي إضافة أو تحديثها، قيّم سلامتها بنفسك.

<a id="faq"></a>

## القيود والأسئلة الشائعة

ترسل الحانة الرسائل وتعريفات الشخصيات وشخصيتك ومدخلات كتاب العالم المطابقة إلى الخدمة المتوافقة مع OpenAI التي تختارها، وقد تُفرض رسوم. لا تُشفّر نسخ المكتبة الاحتياطية وقد تتضمن الشخصيات والمحادثات المحفوظة. تستبعد نسخ الويب الجديدة اتصالات النموذج ومعلماته ومفاتيح API. قد تحتوي النسخ القديمة على هذه البيانات، وتظل المفاتيح في الملفات القديمة بعد التحديث. احتفظ بها في مكان خاص. راجع [الحانة وكتب العالم](SITES.md).

تختلف إمكانات القراءة والتشغيل والتعليقات والاشتراكات والتنزيل حسب الموقع. راجع ما يعرضه التطبيق. قد تتطلب تحديثات المواقع ترقية التطبيق.

يرسل البحث بالصور الصور إلى الخدمة المختارة، وسجله المحلي غير مشفر. تظهر كلمات المرور وملفات Cookie أثناء تسجيل الدخول اليدوي؛ انتبه عند مشاركة الشاشة.

**الموقع أو المحتوى غير متاح؟**

تحقق من الاتصال ثم سجل الدخول أو أكد عمرك أو أكمل تحقق الموقع حسب التعليمات. قد تتطلب بعض المناطق VPN أو وكيلاً؛ يحدد الموقع الأصلي المحتوى والصلاحيات. تستخدم فحوص تاريخ الميلاد المدعومة التاريخ الثابت 1999-12-31 فقط بعد تأكيد البلوغ محلياً، ولا تقرأ تاريخ ميلادك الحقيقي.

**هل يمكن إرسال التعليقات والدردشة؟**

التعليقات والردود ودردشة البث للقراءة فقط. إذا تطلب مورد لعبة رداً لفتح الرابط، يُعرض النص أولاً ولا يُرسل إلا بعد تأكيدك.

**كيف أحفظ المفضلة والتقدم؟**

صدّر أو استعد .parkbak من المزيد ← النسخ الاحتياطي. تدمج الاستعادة البيانات ولا تشمل الملفات المنزلة. يمكنك اختيار تضمين حالة الدخول والتأكيد وملفات Cookie لاستخدامها على جهاز آخر. قد تتطلب الجلسات المنتهية أو المرتبطة بالجهاز تحققاً جديداً. النسخ غير مشفرة؛ احتفظ بها بأمان. لا تشمل .parkbak حفظ الألعاب عبر الإنترنت. يغطي الاستيراد والتصدير المنفصل داخل اللعبة localStorage فقط ولا يشمل IndexedDB؛ الملفات المصدرة غير مشفرة.

**كيف أبلغ عن مشكلة؟**

استخدم Issues مع إصدار التطبيق والموقع وخطوات التكرار. أخفِ الحسابات وCookie وToken والنسخ الاحتياطية والروابط الموقعة الكاملة.

[دليل السجلات](DIAGNOSTICS.md)

## Star History

<a href="https://www.star-history.com/#twobirdsfly/Hentai-Park&amp;Date">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date&amp;theme=dark">
    <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
    <img alt="عدد النجوم حسب التاريخ" src="https://api.star-history.com/svg?repos=twobirdsfly/Hentai-Park&amp;type=Date">
  </picture>
</a>

---

[AGPL-3.0 · الترخيص](../../../LICENSE) · [إشعارات الجهات الخارجية](../../licenses/README.md) · [المنصات](PLATFORMS.md)

</div>
