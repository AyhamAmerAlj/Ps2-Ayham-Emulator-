# Feasibility & limitations / الجدوى والقيود

These are the four checks required before implementation, with what was actually verified.

## 1. Engine: open source and legally compatible

| Candidate | License | iOS support | Verdict |
|---|---|---|---|
| **Play!** (jpd002/Play-) | 2-clause BSD (`License.txt`, verified in the cloned source) | Has an in-tree iOS target (`Source/ui_ios`) and its own iOS CI workflow | **Chosen** |
| PCSX2 | GPL-3.0 | No official iOS port; relies on x86-64/ARM64 recompilers and a desktop-class GPU stack | Rejected |

BSD-2-Clause lets Ayham PS2 ship its own front-end and a distinct name, provided the engine's copyright notice and
license text stay with the source and binary distributions (see `THIRD_PARTY_NOTICES.md`).
Unofficial "PCSX2 for iOS" forks exist, but they are not part of PCSX2 and some are reported as closed-source,
which a GPL project cannot be — so they were not used.

## 2. Can it compile and integrate into iOS?

Verified by reading the pinned source (commit in `PLAY_REF`):
* `CMakeLists.txt` adds `Source/ui_ios` when `TARGET_PLATFORM_IOS` is set.
* `Source/ui_ios` links the engine as the static target `PlayCore` plus `gsh_opengl` (OpenGL ES), optional `gsh_vulkan`
  (MoltenVK), `sh_openal`, and `ui_shared` (game database, title/cover fetching).
* `.github/workflows/build-ios.yaml` in Play! builds an IPA on `macos-latest` with the same CMake/Xcode recipe used here.

Ayham PS2 re-uses exactly those libraries. Only the UI layer differs: SwiftUI + one Objective-C++ bridge
(`AyhamEngine.mm`) that calls the same `CPS2VM`, `CPH_Generic`, `CGSHandler` and bootables-database APIs the stock
front-end calls.

**Not verified:** this repository was written without access to a Mac or Xcode, so the first CI run is the first real
compile. Expect to read `build-logs` and fix small compile errors on that first run. See README "First build".

## 3. iOS limitations that affect PS2 emulation

* **JIT.** Play! generates ARM64 machine code at run time. iOS only lets a process do that while a debugger is attached
  (or with special entitlements Apple does not grant to emulators). Without JIT the app is unusable. You must enable JIT
  each launch with a tool such as SideStore + StikDebug, AltStore (AltServer), or Sideloadly/Xcode. A development
  certificate (`get-task-allow`) is required, which an unsigned IPA gets when you sign it with a development profile.
  This is why the IPA cannot be an App Store build.
* **Performance.** The PS2 is a multi-processor console; even with JIT, many 3D games will not reach full speed on a phone.
  Light 2D games and simple 3D titles are the realistic target. Higher internal resolution costs speed.
* **Resolution scaling.** The engine implements it for the OpenGL ES renderer as powers of two (1×, 2×, 4×, 8×).
  3× is not offered because the engine does not support it. The Vulkan/MoltenVK renderer has no resolution factor in this engine version.
* **VSync.** The engine exposes no VSync option on iOS; frame pacing comes from the engine's own frame limiter
  (on/off setting provided). No VSync switch is shown rather than showing one that does nothing.
* **BIOS.** Play! emulates the PS2 BIOS/kernel (HLE) and does not load a BIOS image. A BIOS "import" that the engine
  ignores would be a fake setting, so the app instead offers an optional *System Files* screen that fills the engine's
  `rom0:` device. No BIOS or game is bundled.
* **Cover art / titles** are fetched over the internet from the metadata service built into the engine; offline you get the file name.
* **Compatibility.** Play! is a work in progress. Check <https://github.com/jpd002/Play-Compatibility>. No claim is made that any given game runs.
* **Controllers.** DualShock 4, DualSense and standard Bluetooth/MFi controllers work through Apple's GameController framework.
  Only the extended-gamepad profile is used (no gyro, touchpad or rumble).

## 4. Can GitHub Actions produce the IPA?

The workflow `.github/workflows/build-ios.yml` mirrors Play!'s own working iOS workflow and adds: pinned engine revision,
overlay step, unsigned packaging (signature stripped), IPA verification, error annotations, and log upload.
**Whether it passes on the first run is unconfirmed** (see §2).

---

# الجدوى والقيود (ملخص بالعربية)

1. **المحرك:** تم اختيار Play! لأنه مفتوح المصدر برخصة BSD-2-Clause (تحققت من ملف الرخصة)، وله هدف iOS رسمي ومسار بناء خاص به. محاكي PCSX2 لا يملك نسخة iOS رسمية ورخصته GPL، فلم يُستخدم.
2. **التكامل:** واجهة SwiftUI + جسر Objective-C++ واحد يستدعي نفس واجهات المحرك التي تستدعيها واجهته الأصلية. **لم أتمكن من الترجمة هنا** (لا يوجد Mac/Xcode)، لذا أول تشغيل على GitHub Actions هو أول ترجمة فعلية، وقد تحتاج إصلاح أخطاء بسيطة.
3. **قيود iOS:** يلزم تفعيل **JIT** في كل تشغيل (SideStore + StikDebug أو AltStore…) وشهادة تطوير؛ الأداء محدود على الهاتف؛ الدقة تضاعفات 2 فقط (1×/2×/4×/8×) ومع OpenGL ES فقط؛ لا يوجد خيار VSync في المحرك؛ المحرك **لا يحتاج BIOS** (محاكاة برمجية) لذلك وفّرت شاشة «ملفات النظام» الاختيارية بدلاً من زر استيراد BIOS وهمي.
4. **GitHub Actions:** المسار مبني على مسار Play! الرسمي ويُنتج IPA غير موقّع كملف Artifact.
