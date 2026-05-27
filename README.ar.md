<div dir="rtl" align="right">

# Nocturne

**مشغّل موسيقى يعمل دون اتصال، مبني على Phantom، مع فاكّ ترميز FLAC مكتوب من الصفر وكلمات أغانٍ متزامنة.**

<img src="assets/negative-mark.svg" alt="Negative" width="64" height="64">

[English](README.md) | **العربية**

<p>
  <a href="https://github.com/Sifr-Dev/nocturne/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/nocturne/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="Tests: 26 passing" src="https://img.shields.io/badge/TESTS-26_PASSING-39c5cf">
  <img alt="License: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

> **اعتمادية الإطار:** Phantom (`Sifr-Dev/Phantom`)، يُستهلك كحزمة وقت بناء
> مثبَّتة في `build.zig.zon` عند الالتزام `cfc3684` (Phantom 0.2.0). تُدمج وحدات
> الإطار في الملف التنفيذي؛ لا شيء يثبّت Phantom أو يربطه أو يشغّله وقت التشغيل.
> اسم المنتج ومعرّف المستودع لم يتغيّرا.

## ما هو Nocturne

Nocturne يفكّ ترميز ملفات FLAC، ويقرأ الكلمات المتزامنة، ويشغّل عبر خدمة الصوت
المحلية، ويُصيّر المزيجات إلى WAV دون اتصال شبكي. فاكّ ترميز FLAC، ومُعيد
الْتَقْطِيع (resampler)، وقوائم التشغيل، ومعالجة الكلمات في هذا المستودع؛ ولا
يستخدم إطار وسائط من النظام، ولا يحتاج وقت تشغيل Phantom مثبَّتًا بشكل منفصل.

## القدرات الحالية

- **فاكّ ترميز FLAC مكتوب من الصفر**: `src/audio/flac.zig`؛
  `zig build test-audio` (4 اختبارات) يقارن المخرجات المفكوكة بأداتَي المرجع
  `flac` و`ffmpeg` على ملفات اختبار مُولَّدة.
- **كلمات متزامنة**: ملفات LRC الجانبية وتعليقات VORBIS LYRICS المضمَّنة،
  `src/audio/lrc.zig`؛ تغطّيها مجموعة الصوت ومسار المشغّل في
  `src/audio/player.zig`.
- **قوائم تشغيل M3U/M3U8 ومسح المكتبة**: `src/audio/playlist.zig`،
  `src/main.zig`؛ تحليل قوائم التشغيل واستكشاف المجموعة يغطّيهما
  `zig build probe -- /path/to/music`.
- **إعادة أخذ عيّنات حتمية وتحويل صيغة المخرجات**: `src/resampler.zig`،
  `src/output_format.zig`؛ `zig build test-format` (17 اختبارًا) يغطّي تحويل
  المعدّل ومعالجة عمق البت وحدود القص وإعادة الإنتاج.
- **تحويل محدود للتفاعل عند التشغيل**: تُحوَّل المصادر أحادية وقناتَي الستيريو
  إلى ستيريو 16-بت بإشارة عند معدّل المصدر؛ وتُرفض المصادر متعددة القنوات
  صراحةً. `tests/playback_test.zig` (5 اختبارات) يؤكّد الحدود.
- **إخراج صوتي عبر مَصبّ Phantom**: `phantom-audio` (Pulse/PipeWire أولًا، ثم
  ALSA)، يُحمَّل بـ dlopen؛ لا اعتمادية صوتية وقت الربط. ملف
  `src/audio/pulse.zig` المُضمَّن سابقًا محفوظ لكنه لم يعد على مسار التشغيل.
- **تلاشٍ متقاطع مطابق للعيّنة**: `src/audio/player.zig`، تغطّيه مجموعة
  التشغيل.
- **واجهة Phantom أصلية**: قائمة المكتبة، وعرض "قيد التشغيل الآن"، والتقدّم،
  ولوحة الكلمات، وتحكّم التلاشي المتقاطع في `src/main.zig`.
- **تصيير WAV دون اتصال**: `--render-wav OUT.wav` يكتب المزيج دون خادم صوت؛
  تستخدمه الاختبارات.

## البدء السريع

```sh
git clone https://github.com/Sifr-Dev/nocturne.git nocturne
cd nocturne
zig build                       # يجلب Phantom من الالتزام المثبَّت في build.zig.zon
zig build dist -Doptimize=ReleaseSafe

./zig-out/bin/nocturne /path/to/music
./zig-out/bin/nocturne /path/to/music --render-wav /tmp/mix.wav
```

المتطلبات: Zig 0.17.1، ومدير تركيبات Wayland للاستخدام التفاعلي، وخدمة PulseAudio
أو خدمة PipeWire المتوافقة مع PulseAudio للصوت. تصيير WAV دون اتصال لا يحتاج مدير
تركيبات ولا خادم صوت. ولا تُحتاج `flac` و`ffmpeg` إلا للاختبار التفاضلي. ولا حاجة
إلى نسخة Phantom محلية أو تثبيت: `zig build` يجلب الحزمة المثبَّتة.

## اعتمادية Phantom

Phantom حزمة Zig لوقت البناء، لا نسخة شقيقة ولا وقت تشغيل. يثبّت `build.zig.zon`
الالتزام الصادر:

```zig
.phantom = .{
    .url = "git+https://github.com/Sifr-Dev/Phantom#cfc3684d99c967220ff4cf9d0cdb9874833bc878",
    .hash = "phantom-0.2.0-MNCQvL0SEQC4TRxD0xep3cPDqch8lXQxxq7cygW6dH9G",
},
```

صيغة `git+https` مقصودة: النسخة المحلية تضع `build.zig.zon` في جذر الحزمة، بينما
تنزيل GitHub بصيغة `archive/<sha>.tar.gz` يلفّ كل شيء في مجلد `Phantom-<sha>/`،
وهو ما يعتبره Zig حزمة بلا بيان (manifest).

يستهلك `build.zig` الاعتمادية عبر رسم الحزم:

```zig
const phantom = b.dependency("phantom", .{ .target = target, .optimize = optimize });
const ui = phantom.module("phantom");          // وقت التشغيل، والواجهة، والعناصر
const sink = phantom.module("phantom-audio");  // مخرج التشغيل
```

يستورد Nocturne وحدة `phantom` للواجهة و`phantom-audio` للتشغيل. أما فاكّ ترميز
FLAC ومُعيد أخذ العيّنات وقوائم التشغيل والكلمات فتبقى في هذا المستودع. تُدمج
الوحدات في `nocturne`؛ ويُظهر `ldd` libc وlibm ومحمّل ELF فقط
(`zig build standalone` يفرض ذلك).

للتطوير المحلي مقابل نسخة Phantom غير المُحزَّمة، تجاوز الاعتمادية مؤقتًا، ولا
تُثبّتها في المستودع:

```sh
zig fetch --save=phantom ../Phantom
zig build && zig build test
git checkout build.zig.zon      # استعادة الاعتمادية المثبَّتة
```

## التحقق

شُغِّل على العتاد التالي (Ryzen 7 7435HS، RTX 4060 Laptop، Linux، Zig 0.17.1، مع
تثبيت `flac` و`ffmpeg`):

```sh
zig build
zig build test --summary all            # الصوت والتشغيل والصيغة
zig build test-audio --summary all
zig build test-playback --summary all
zig build test-format --summary all
zig build -Doptimize=ReleaseSafe
zig build standalone                    # إثبات ldd/NEEDED: مكتبات النظام فقط
```

النتيجة: كل الأوامر تخرج بالرمز 0. إجمالي الاختبارات: **26 اختبارًا ناجحًا**:
الصوت 4، والتشغيل 5، والصيغة ومُعيد أخذ العيّنات 17. تحتاج مجموعة الصوت إلى
البرامج الخارجية `flac` و`ffmpeg`؛ ولا تنجح صامتةً دونها.

## البنية

```text
src/main.zig           نقطة دخول التطبيق، وواجهة المكتبة/قيد التشغيل/الكلمات، وسطر الأوامر
src/audio/flac.zig     فاكّ ترميز FLAC مكتوب من الصفر
src/audio/lrc.zig      تحليل LRC وVORBIS LYRICS المضمَّنة
src/audio/playlist.zig تحليل M3U/M3U8 ومسح المجموعة
src/audio/player.zig   حالة التشغيل، والتلاشي المتقاطع، وتصيير WAV
src/audio/pulse.zig    إخراج PulseAudio-simple عبر dlopen
src/audio/wav.zig      قراءة وكتابة WAV المستخدمة في الاختبارات والتصيير
src/resampler.zig      تحويل حتمي للمعدّل
src/output_format.zig  تحويل صيغة المصدر إلى المخرجات وحدودها
tests/                 مجموعات الصوت التفاضلية وحدود التشغيل ومُعيد أخذ العيّنات
```

## القيود

- التشغيل التفاعلي يدعم أحادي الصوت والستيريو فقط؛ ويُرفض ما يزيد على قناتين
  بتشخيص بدل خلطه إلى الأسفل (downmix).
- تُحوَّل المخرجات التفاعلية إلى PCM 16-بت بإشارة؛ ولا يُدَّعى التشغيل المطابق
  للبت على العتاد ولا الإخراج بلا فجوات.
- يغطّي فاكّ الترميز مجموعة FLAC التي تمرّنها ملفات الاختبار والمجموعة المحلية؛
  وتُبلَّغ تخطيطات البيانات الوصفية الغريبة والترميزات غير المدعومة كأخطاء، لا
  تُتخطّى صامتةً.
- لا شبكة ولا بثّ ولا تكامل بيانات وصفية عبر الإنترنت، بحكم التصميم.
- مجموعة التحقق (مجلد موسيقى محلي يُمرَّر عبر `-Dmusic-dir`) محلية وغير موزَّعة مع هذا المستودع.

## خطة العمل (غير مُنفَّذة)

- فكّ ترميز متعدد القنوات وسياسة خلط سفلي صريحة.
- تشغيل بلا فجوات وإخراج مطابق للبت إلى الجهاز.
- تغطية أوسع لمطابقة FLAC والبيانات الوصفية.
- حزم إصدار جاهزة.

## الترخيص

MIT، راجع `LICENSE`.

[النسخة الإنجليزية](README.md)

</div>
