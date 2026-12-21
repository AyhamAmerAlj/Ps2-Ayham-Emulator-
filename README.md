<p align="center"><img src="docs/logo.png" width="320" alt="Ayham PS2"></p>

# Ayham PS2

واجهة iPhone لمحاكي PlayStation 2 الحقيقي **Play!** (مفتوح المصدر، BSD-2-Clause)، بتصميم Liquid Glass، تدعم العربية والإنجليزية والوضع الداكن، وتُبنى بالكامل على **GitHub Actions** بدون Mac.

A SwiftUI front-end for the real, open-source **Play!** PS2 emulation core. Builds an **unsigned IPA** on GitHub Actions, no local Mac needed.

> ⚠️ **حالة المشروع / Status:** الشيفرة مكتوبة ومراجعة يدوياً مقابل الشيفرة الفعلية للمحرك، لكنها **لم تُترجم بعد** لأنني لم أملك Mac أو Xcode. أول تشغيل للـ workflow هو أول ترجمة حقيقية؛ توقّع إصلاح أخطاء صغيرة (انظر «أول بناء»). لا يوجد أي تقليد للمحاكاة: كل تشغيل ألعاب يمرّ عبر محرك Play!.

## ما الذي يعمل (مرتبط بالمحرك فعلاً)

| الميزة | التنفيذ |
|---|---|
| تشغيل ألعاب PS2 | `CPS2VM` من Play! عبر `AyhamEngine.mm` |
| الصيغ | ما يدعمه Play! فعلياً: **ISO, CHD, CSO, ISZ, CUE (+BIN), MDS (+MDF), ELF**. عند الاستيراد اختر ملف `.cue` مع ملفات `.bin` معاً، و`.mds` مع `.mdf`. صيغ أخرى (مثل NRG) غير مدعومة من المحرك، حوّلها إلى ISO أو CHD |
| الاستيراد | من تطبيق الملفات (نسخ إلى Documents) أو بنسخ الملفات مباشرة إلى مجلد التطبيق في «الملفات» |
| الاكتشاف/التنظيم | قاعدة بيانات Play! (`BootablesDbClient`): معرّف القرص، العنوان، الغلاف (يتطلب إنترنت) |
| الدقة الداخلية | 1× / 2× / 4× / 8× (مع OpenGL ES فقط — المحرك لا يدعم 3×) |
| عدّاد الأداء | **FPS العرض** منفصل عن **سرعة المحاكاة %** (مقارنة بـ 59.94Hz) |
| الإعدادات | محدد الإطارات، ملاءمة الشاشة، 16:9، قراءات ذاكرة GS، الصوت، الرندر (OpenGL ES / Vulkan إن توفر) |
| إعدادات جاهزة | أداء / متوازن / جودة / توافق + إعادة الضبط |
| يد التحكم | GameController: DualShock 4 وDualSense وبلوتوث، تبديل تلقائي، ربط مخصص للأزرار، عصيّ أنالوج |
| ذراع الشاشة | أزرار، D-pad، عصاوان، اهتزاز، شفافية |
| المكتبة | أغلفة، مفضلة، آخر ما لُعب، «تابع اللعب»، معلومات اللعبة، حفظ/تحميل الحالة (4 خانات) |

## ما لا يوجد ولماذا

* **ألعاب PlayStation 1:** غير مدعومة. Play! محاكي PS2 فقط ولا يشغّل أقراص PS1. تشغيلها يحتاج محركاً ثانياً (مثل PCSX-ReARMed برخصة GPL) ودمجاً منفصلاً.
* **BIOS:** Play! يحاكي الـ BIOS برمجياً ولا يقرأ ملف BIOS، فلا يوجد زر «استيراد BIOS» (سيكون وهمياً). بدلاً منه: **الإعدادات › ملفات النظام (اختياري)** تملأ جهاز `rom0:` لبعض الألعاب النادرة التي تحتاج ملفات منه.
* **VSync:** المحرك لا يوفّر خياراً على iOS، فلم أضف مفتاحاً وهمياً.
* **دقة 3×:** غير مدعومة في المحرك (قوى العدد 2 فقط).
* **لا ضمان للتوافق:** Play! قيد التطوير. تحقق من [قائمة التوافق](https://github.com/jpd002/Play-Compatibility). كثير من الألعاب ثلاثية الأبعاد لن تعمل بسرعة كاملة على الهاتف.
* التفاصيل الكاملة: [`docs/FEASIBILITY.md`](docs/FEASIBILITY.md).

## أول بناء (على GitHub)

1. أنشئ مستودعاً فارغاً على GitHub، ثم من جهازك (أو ارفع الملفات من المتصفح):
   ```bash
   git remote add origin https://github.com/AyhamAmerAlj/Ps2-Ayham-Emulator-.git
   git push -u origin main
   ```
2. تبويب **Actions › Build unsigned IPA › Run workflow** (يعمل تلقائياً عند push أيضاً). المدة التقريبية 30–90 دقيقة لأن المحرك يُبنى من المصدر.
3. عند الانتهاء: ملف **`AyhamPS2-unsigned-ipa`** في صفحة التشغيل (Artifacts). والسجلات في **`build-logs`**، وملخص الأخطاء في صفحة Summary.
4. إن فشل البناء: افتح `build-logs/02-build.log` أو الملخص، وأرسل لي الأسطر التي فيها `error:` لأصلحها.

يُثبّت المحرك على إصدار محدد في ملف `PLAY_REF` لضمان إعادة البناء؛ يمكنك تمرير إصدار آخر من «Run workflow».

## التوقيع والتثبيت

الـ IPA **غير موقّع**. وقّعه بشهادتك الخاصة ثم ثبّته بإحدى الطرق:

* **SideStore / AltStore** (شهادة Apple ID مجانية أو مطوّر مدفوع): افتح الـ IPA من التطبيق وسيوقّعه ويثبّته.
* **Sideloadly** (Windows/Mac): اسحب الـ IPA وسجّل الدخول بـ Apple ID.
* **شهادتك المدفوعة:** وقّع بأي أداة (`zsign`, Signulous, إلخ) مع ملف provisioning يحتوي **`get-task-allow`** (شهادة تطوير، لا توزيع).

### تفعيل JIT (إلزامي)
المحرك يولّد كود الآلة أثناء التشغيل وiOS يمنع ذلك إلا مع مُنقّح (debugger) متصل. بدون JIT لن يعمل التطبيق بشكل مقبول. بعد كل تشغيل للتطبيق فعّل JIT بأحد: **StikDebug** (مع SideStore، على iOS 17.4+)، أو **AltServer › Enable JIT**، أو Sideloadly/Xcode. يحتاج ذلك شهادة تطوير (ليس نسخة App Store).

## استيراد الألعاب و BIOS

* **الألعاب (تملكها قانونياً):** في تبويب المكتبة اضغط **+** واختر ملفات ISO/CHD من «الملفات». أو افتح «الملفات › على iPhone › Ayham PS2» وانسخ الملفات إليه، ثم اسحب للتحديث. النسخ عبر زر + ينسخ الملف داخل التطبيق (يضاعف المساحة)، لذلك للألعاب الكبيرة يُفضّل النسخ المباشر إلى المجلد.
* **BIOS:** غير مطلوب. (انظر ملفات النظام أعلاه.) لا يتضمن المشروع أي BIOS أو ألعاب تجارية، ولا تشاركها.
* الأغلفة والعناوين تُجلب من الإنترنت؛ دون اتصال ترى اسم الملف.

## هيكل المستودع

```
PLAY_REF                         إصدار Play! المثبّت
scripts/apply_overlay.sh         ينسخ الواجهة داخل شجرة Play! ويوجّه CMake إليها
overlay/Source/ui_ayham/
  AyhamEngine.h/.mm              جسر Objective-C++ إلى المحرك
  CMakeLists.txt, Info.plist.in  هدف التطبيق
  Swift/                         SwiftUI: المكتبة، اللعب، الإعدادات، اليد، الذراع، Liquid Glass
  Swift/Resources/{en,ar}.lproj  الترجمات
.github/workflows/build-ios.yml  البناء وحزم الـ IPA غير الموقّع
```

> لم أُنشئ مشروع `.xcodeproj` مكتوباً يدوياً: المحرك يُبنى بـ CMake ويولّد مشروع Xcode أثناء البناء (كما يفعل Play! نفسه)، وهذا أكثر موثوقية من ملف مشروع لا أستطيع اختباره.

## English summary

* Engine: Play! (BSD-2-Clause), pinned in `PLAY_REF`. Front-end: SwiftUI + one Obj-C++ bridge. Build: CMake → Xcode generator on `macos-latest`.
* Output: `AyhamPS2-unsigned-ipa` artifact. Sign it yourself (SideStore, AltStore, Sideloadly, or your own certificate with `get-task-allow`).
* **JIT is required** and must be enabled each launch. No BIOS is needed (Play! uses HLE). Resolution: 1×/2×/4×/8× on OpenGL ES.
* The code has **not been compiled yet** (no Mac available while writing); first CI run may need small fixes.

## License

Ayham PS2 front-end code: BSD-2-Clause (see `LICENSE`). Play! is © Jean-Philip Desjardins, BSD-2-Clause; see `THIRD_PARTY_NOTICES.md`. "PlayStation" is a trademark of Sony Interactive Entertainment; this project is unaffiliated.

---

## إضافة الألعاب بسهولة / Easy game import

- زر **+** → اختر ملفات أو **مجلد كامل** / Tap **+** and pick files or a whole folder.
- من تطبيق الملفات: اضغط على اللعبة → مشاركة → **Ayham PS2** / In Files: share → **Ayham PS2**.
- انسخ الملفات مباشرة إلى مجلد **Ayham PS2** داخل الملفات؛ تظهر تلقائياً عند فتح التطبيق / Copy straight into the *Ayham PS2* folder in Files; they appear on next open.
- سحب وإفلات (iPad / Split View) / Drag & drop.

## JIT

التطبيق **لا يستطيع** تفعيل JIT لنفسه (قيد من iOS). يعرض التطبيق حالة JIT ويخبرك إذا كان مطفياً. فعّله بـ StikDebug أو SideStore/AltStore/AltServer ثم تختفي الرسالة تلقائياً.
The app cannot enable JIT on itself (an iOS restriction). It shows the live JIT status and tells you when it is off; enable it with StikDebug, SideStore/AltStore or AltServer.
