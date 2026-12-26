<div dir="rtl" align="right">

# Nocturne

<p align="center"><img src="assets/brand/product.svg" alt="Nocturne" width="64" height="64"></p>

[English](README.md) | **العربية**

**مشغّل موسيقى يعمل دون اتصال لمكتبات FLAC المحلية. يفكّ ترميز FLAC من الصفر، ويقرأ الكلمات المتزامنة، ويشغّل الصوت عبر خدمة الصوت المحلية، ويصيّر المزيج إلى WAV. يعمل على لينكس، ويرسم واجهته بإطار Phantom، ولا يفتح اتصالًا بالشبكة.**

<p>
  <a href="https://github.com/Sifr-Dev/nocturne/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/nocturne/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="اختبارات: 26 ناجحًا" src="https://img.shields.io/badge/TESTS-26_PASSING-39c5cf">
  <img alt="الترخيص: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

## ما هو Nocturne

يشغّل Nocturne ملفات FLAC الأصلية من مجلد أو من قائمة M3U/M3U8. يفكّ ترميز كل مقطع داخل العملية نفسها، ويحوّله إلى ستيريو 16-بت بمعدّل 44.1 كيلوهرتز، ثم يرسله إلى خدمة الصوت المحلية عبر مصبّ `phantom-audio` من Phantom. فاكّ الترميز ومُعيد أخذ العيّنات ومحلّل قوائم التشغيل ومحلّل الكلمات والمزج المتقاطع كلها في هذا المستودع. لا يستخدم libFLAC ولا GStreamer ولا FFmpeg وقت التشغيل، ولا يحتاج وقت تشغيل Phantom: تُدمج وحدات الإطار في الملف التنفيذي.

ويستطيع الملف التنفيذي نفسه تصيير المزيج إلى WAV بصيغة 16-بت دون خادم صوت. هذا هو المسار المستخدم لفحص سلوك التشغيل على أجهزة لا تحتوي على صوت.

## لمن

- لمستخدمي لينكس الذين يملكون مكتبة FLAC محلية ويريدون مشغّلًا أصليًا صغيرًا دون خدمة مكتبة.
- لمن يريد قراءة فاكّ ترميز FLAC صغير بما يكفي للمتابعة، بدءًا من قارئ بتات.
- لمن يريد كلمات موقّتة من ملف `.lrc` مجاور أو من تعليق `LYRICS` داخل FLAC دون قاعدة بيانات.

وهو ليس عميل بثّ، ولا محرّر وسوم، ولا مدير مكتبات، ولا مشغّلًا متعدد المنصّات.

## فاكّ ترميز FLAC

`src/audio/flac.zig` فاكّ ترميز FLAC أصلي (RFC 9639) مكتوب من الصفر. يقرأ بيانات STREAMINFO وVORBIS_COMMENT، ورؤوس الإطارات مع CRC-8، والإطارات الفرعية بصيغ CONSTANT وVERBATIM وFIXED(0-4) وLPC(1-32) مع بواقٍ مرمّزة بـ Rice وبتات مهملة. يفكّ تعيينات القنوات المستقلة وleft/side وright/side وmid/side، ويتحقق من CRC-16 لكل إطار، ويقارن بصمة MD5 في STREAMINFO بالعيّنات المفكوكة.

يدعم 8 و12 و16 و20 و24 بت، ومن قناة واحدة إلى ثماني قنوات، وأكواد معدّل العيّنات المعرّفة في RFC 9639. ويعيد خطأً مسمّى عند المدخل غير المدعوم، مثل `NotFlac` أو `Crc16Mismatch` أو `InvalidLpcPrecision`، بدل إنتاج صوت مُخمَّن. الصيغة المدعومة هي FLAC الأصلي فقط: ملفات FLAC داخل Ogg تُرفض عند فحص الحاوية.

يُختبر فاكّ الترميز مقابل الأدوات المرجعية على ملفات مولّدة. يولّد `zig build test-audio` ملفات WAV للاختبار، ويرمّزها بـ `flac`، ثم يفكّ ترميز الناتج بـ `ffmpeg` وبـ Nocturne، ويقارن كل عيّنة. ويفعل `zig build verify` الشيء نفسه لمجلد من الملفات الحقيقية. التفاصيل والأعداد في [التحقق](docs/verification.md).

## الكلمات المتزامنة

لكل مقطع يبحث Nocturne عن ملف جانبي باسم `<track>.lrc`، ثم عن مدخل `LYRICS` في تعليق VORBIS داخل FLAC. يقبل المحلّل طوابع `[mm:ss.xx]` و`[hh:mm:ss.xx]`، ويحتفظ بعدّة طوابع في السطر الواحد، ويتجاهل وسوم البيانات مثل `[ti:]`، ويرتّب الناتج زمنيًا.

أثناء التشغيل يكون السطر النشط آخر سطر زمنه يساوي موضع الإخراج الحالي أو يسبقه. تعرض لوحة الكلمات نافذة من ثلاثة أسطر حول السطر النشط. يأتي التوقيت من ساعة التشغيل بعدد إطارات الإخراج عند 44.1 كيلوهرتز، لا من معدّل الملف المصدر، فيبقى المقطع المُعاد أخذ عيّناته متوافقًا مع ما يُسمع. لا يوجد ضبط لإزاحة الكلمات، ولا معالجة للكلمات غير الموقّتة: ملف LRC بلا طوابع زمنية يعطي لوحة كلمات فارغة.

## البناء

يثبّت Nocturne إصدار Zig 0.17.1 في `build.zig.zon`، ويبني مقابل Phantom 0.2.0 عند الالتزام `b4aed7a`. يجلب `zig build` تلك الحزمة عبر `git+https`، ويدمجها في الملف التنفيذي، ويثبّت `zig-out/bin/nocturne`. يحتاج إظهار النافذة إلى مدير تركيبات Wayland، ويحتاج الصوت إلى PulseAudio أو خدمة PipeWire المتوافقة مع PulseAudio. وتحتاج الاختبارات التفاضلية لفاكّ الترميز إلى أداتَي `flac` و`ffmpeg`.

```sh
git clone https://github.com/Sifr-Dev/nocturne.git
cd nocturne
zig build
zig build test --summary all
```

## البدء السريع

```sh
./zig-out/bin/nocturne /path/to/music
./zig-out/bin/nocturne /path/to/music --render-wav mix.wav
```

إذا كان المسار مجلدًا، يبحث Nocturne فيه عن ملفات `.flac` ويتجاهل المجلدات الفرعية. وإذا كان ملف `.m3u` أو `.m3u8`، يقرأه كقائمة تشغيل، ويأخذ العناوين من `#EXTINF`، ويحلّ المسارات النسبية مقابل مجلد القائمة. مفتاح المسافة يوقف التشغيل ويستأنفه، والمفتاحان `n` و`p` ينقلان إلى المقطع التالي والسابق، ومفتاح Escape يخرج. وفي النافذة أزرار نقل، ومنزلق صوت، ومنزلق مزج متقاطع.

يكتب أمر التصيير WAV بصيغة PCM 16-بت بمعدّل عيّنات المقطع الأول، ولا يحتاج مدير تركيبات ولا خادم صوت.

ما شُغّل على جهاز البناء: `zig build`، و`zig build test --summary all` بنتيجة 26 من 26 اختبارًا ناجحًا، و`zig build verify -Dmusic-dir=...` على مجموعة من أربعة ملفات بنتيجة `checked=4 exact=4`، و`zig build -Doptimize=ReleaseSafe`، و`zig build standalone`، ومسار `--render-wav` على مجلد فيه مقطعان. أنتج التصيير ملف `pcm_s16le` بمعدّل 44100 هرتز وقناتين ومدة 2.000 ثانية. يحتاج التشغيل التفاعلي إلى مدير تركيبات Wayland وخدمة صوت تعمل، ولم يُجرَّب في تلك البيئة.

## الوثائق (بالإنجليزية)

- [البنية](docs/architecture.md): خط أنابيب التشغيل، وبنية فاكّ الترميز، وتوقيت الكلمات.
- [التحقق](docs/verification.md): جرد الاختبارات، ومطابقة فاكّ الترميز، والفجوات.
- [النسخ العربية](docs/ar/): المستندات الثلاثة أعلاه، صفحة لكل صفحة إنجليزية.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://salahi.dev/work/nocturne">Nocturne</a> · part of <a href="https://salahi.dev">Sifr</a> · <a href="assets/brand/README.md">Brand assets</a></sub></p>

## الترخيص

MIT. حقوق النشر (c) 2026 Mohamed Abdullah Salahi. راجع [LICENSE](LICENSE).

[النسخة الإنجليزية](README.md)

</div>
