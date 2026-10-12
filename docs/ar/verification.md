<div dir="rtl" align="right">

[English](../verification.md) | **العربية**

# التحقق

تسجّل هذه الصفحة ما شُغّل، وعلى أي مضيف، وما كانت النتائج. وتسرد أيضًا الفحوص غير
الموجودة، لتكون الفجوات مرئية.

## المضيف والأدوات

| البند | القيمة |
| --- | --- |
| النواة | Linux 7.3.6-zen1-1-zen x86_64 |
| المعالج | AMD Ryzen 7 7435HS، 16 خيطًا |
| Zig | 0.17.1 |
| flac | 1.5.0 |
| ffmpeg | n9.1 |
| الدليل المؤقت | `/home/sifr/.cache/nocturne-tmp` |

سُلسلت أوامر البناء عبر `/home/sifr/Workspaces/negative-build/bin/with-build-lock`
على هذا المضيف. والأوامر أدناه هي أوامر Zig والمشغّل الأساسية.

## البناء

```sh
zig build
zig build -Doptimize=ReleaseSafe
zig build dist -Doptimize=ReleaseSafe
zig build standalone
```

خرجت الأربعة كلها بالرمز 0. وجلب `zig build` الإصدار Phantom 0.2.0 عند الالتزام
`cfc3684` من التثبيت في `build.zig.zon`. وأنتج بناءا ReleaseSafe وdist الملف
`zig-out/bin/nocturne`. وطبع `zig build standalone`:

```text
STANDALONE_OK: system libraries only, no Phantom at runtime
```

وأبلغ `ldd` على الملف التنفيذي عن `libm.so.6` و`libc.so.6` و
`ld-linux-x86-64.so.2`. وأبلغ `readelf -d` عن مدخلات `NEEDED` الثلاثة تلك ودون
أي مكتبة إطار عمل.

## مجموعة الاختبارات

```sh
zig build test --summary all
```

النتيجة: نجح 26 من 26 اختبارًا، وخروج 0.

يتخطى اختبارا مطابقة FLAC بـ `AUDIO_FLAC_SKIP` عند غياب `flac` أو `ffmpeg`، فتمر
المجموعة دون فك أي شيء على جهاز بلا هاتين الأداتين. وعلى هذا المضيف كانتا
موجودتين، وتؤكد أسطر `FLAC_BITEXACT_OK` في مخرجات الاختبار أن الملفات الستة كلها
قد رُمّزت وفُكّت وقُورنت.

| المجموعة | الخطوة | الاختبارات | المحتوى |
| --- | --- | --- | --- |
| الصوت | `test-audio` | 4 | اختبارا مطابقة FLAC، واختبارا ذهاب وعودة لـ WAV |
| التشغيل | `test-playback` | 5 | حدود تحويل الصيغة الثابتة ومعالجة القنوات |
| الصيغة | `test-format` | 17 | إعادة أخذ عينات حتمية وتحويل صيغة الإخراج |

### الصوت، 4 اختبارات

1. `flac decoder bit-exact vs flac+ffmpeg CLI fixtures (bps/rates/channels/levels)`
2. `flac right/side channel assignment is bit-exact`
3. `wav write/read roundtrip 16-bit stereo`
4. `wav write/read roundtrip 24-bit`

### التشغيل، 5 اختبارات

1. `playback conversion duplicates mono into a bounded stereo buffer`
2. `playback conversion retains stereo sample order`
3. `unsupported multichannel playback is rejected before allocating a stereo buffer`
4. `a 48 kHz source is resampled to the 44.1 kHz playback format`
5. `a 96 kHz multichannel source is still rejected after rate conversion is available`

### الصيغة، 17 اختبارًا

1. `equal rates reproduce the input exactly for every chunk size`
2. `equal-rate conversion keeps decoded 16-bit samples bit-identical`
3. `output is independent of chunk boundaries across many ratios`
4. `streaming output matches an independent whole-buffer reference`
5. `output frame counts match the rational ratio for every rate pair`
6. `a sustained passband tone keeps its amplitude after conversion`
7. `content above the target Nyquist limit is rejected when downsampling`
8. `downsampling attenuates an aliasing tone by more than 40 dB`
9. `mono and stereo produce the same per-channel content`
10. `one-frame and empty streams are handled without drift`
11. `a fully drained stream stays drained`
12. `invalid formats and malformed buffers are rejected`
13. `extreme ratios still terminate and stay chunk-invariant`
14. `degenerate ratios are rejected instead of building a collapsed kernel`
15. `24-bit and 32-bit sources reach full scale without clipping artifacts`
16. `samples outside the declared bit depth are rejected`
17. `resampled output is deterministic across repeated runs`

## مطابقة فك الترميز

يولّد اختبار الصوت ملفات WAV من إشارة حتمية، ويرمّز كل ملف بمرمّز `flac`
المرجعي، ويفك ترميز FLAC بـ `ffmpeg` إلى 32 بت بإشارة little-endian، ويفك ترميز
الملف نفسه بـ Nocturne، ويقارن كل عيّنة بعد المحاذاة. وعدم تطابق واحد يفشل
الاختبار.

| الملف | المعدل | القنوات | البتات | العيّنات | عدم التطابق | MD5 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `s16_44k_st` | 44100 | 2 | 16 | 44100 | 0 | ok |
| `s24_48k_st` | 48000 | 2 | 24 | 48000 | 0 | ok |
| `s16_96k_mono` | 96000 | 1 | 16 | 48000 | 0 | ok |
| `s24_44k_st` | 44100 | 2 | 24 | 44100 | 0 | ok |
| `s16_8k_mono` | 8000 | 1 | 16 | 4000 | 0 | ok |
| `s16_44k_st_l8` | 44100 | 2 | 16 | 88200 | 0 | ok |

ويفرض اختبار يمين/جانبي المنفصل إسناد القنوات 9 بإشارة ستيريو شديدة اللاتماثل
ويقارن 80000 عيّنة. النتيجة: 0 عدم تطابق، وMD5 سليم.

## التحقق بملفات حقيقية

وُلّدت مجموعة من أربعة ملفات بأدوات النظام:

```sh
ffmpeg -v error -y -f lavfi -i "sine=frequency=440:sample_rate=44100:duration=2" -ac 2 -c:a pcm_s16le tone16.wav
ffmpeg -v error -y -f lavfi -i "sine=frequency=997:sample_rate=48000:duration=2" -ac 2 -c:a pcm_s24le tone24.wav
ffmpeg -v error -y -f lavfi -i "sine=frequency=220:sample_rate=96000:duration=2" -ac 1 -c:a pcm_s16le mono96.wav
ffmpeg -v error -y -f lavfi -i "sine=frequency=1234:sample_rate=44100:duration=2" -af "volume=0.4" -ac 2 -c:a pcm_s24le quiet24.wav
flac -f -s -8 -e -p -o tone16.flac tone16.wav
flac -f -s -5 -o tone24.flac tone24.wav
flac -f -s -8 -o mono96.flac mono96.wav
flac -f -s -0 -o quiet24.flac quiet24.wav
```

ثم قُورن فاكّ الترميز بـ `ffmpeg` في كل عيّنة:

```sh
zig build verify -Dmusic-dir=/home/sifr/.cache/nocturne-tmp/flac-corpus
```

المخرجات:

```text
VERIFY_OK mono96.flac samples=192000 ch=1 bps=16 rate=96000 md5_ok=true
VERIFY_OK quiet24.flac samples=176400 ch=2 bps=24 rate=44100 md5_ok=true
VERIFY_OK tone16.flac samples=176400 ch=2 bps=16 rate=44100 md5_ok=true
VERIFY_OK tone24.flac samples=192000 ch=2 bps=24 rate=48000 md5_ok=true
VERIFY_SUMMARY checked=4 exact=4
```

والمجموعة نفسها عبر probe:

```sh
zig build probe -Dmusic-dir=/home/sifr/.cache/nocturne-tmp/flac-corpus
```

```text
COLLECTION_SUMMARY files=4 ok=4 failed=0 md5_bad=0 md5_unset=0
```

### التحقق المتبادل مع فاكّات الترميز المرجعية

قُورن Nocturne بـ `ffmpeg`. وللتأكد من أن `ffmpeg` مرجع صالح هنا، فُك ترميز كل
FLAC أيضًا بـ `flac -d --force-raw-format --endian=little --sign=signed` وقُورن
بمخرجات `s32le` من `ffmpeg` بعد تمديد الإشارة. واتفق فاكّا الترميز المرجعيان على
كل عيّنة في الملفات الأربعة كلها (`ref_decoders_differ=0`). فـ Nocturne يطابق
الفاكّين المرجعيين بايتًا ببايت في هذه المجموعة.

## مسار العرض

```sh
./zig-out/bin/nocturne /home/sifr/.cache/nocturne-tmp/demo --render-wav /home/sifr/.cache/nocturne-tmp/render.wav
```

كان في الدليل مساران ستيريو عند 44.1 kHz (`tone16.flac` بـ 16 بت، و`quiet24.flac`
بـ 24 بت). المخرجات:

```text
NOCTURNE_LIB dir=/home/sifr/.cache/nocturne-tmp/demo tracks=2
NOCTURNE_RENDER_OK tracks=2 samples=176400 rate=44100 out=/home/sifr/.cache/nocturne-tmp/render.wav
```

وأبلغ `ffprobe` عن `pcm_s16le`، و44100 Hz، وقناتين، ومدة 2.000000. والعرض 176400
عيّنة متشابكة، أي 88200 إطارًا، وهي النتيجة المتوقعة لمساريْن مدة كل منهما 2
ثانية مع دمج متقاطع مدته 2 ثانية.

في مسار العرض عيب عند المصادر الأعرض من 16 بت. فـ `src/main.zig` يحدّ قيم
العيّنات الخام عند 32767 بدلًا من التعيير حسب عمق بت المصدر. وفي هذا التشغيل
بلغت 128080 من 176400 عيّنة إخراج المدى الكامل وكانت الذروة 32767. فمسار 24 بت
يُقصّ في `--render-wav`. والمسار التفاعلي يعيّر حسب عمق البت وهو غير متأثر.

## اختبارات موجودة لكنها خارج `zig build test`

يبني `zig build test` ثلاثة جذور اختبار: `src/audio/audio_test.zig` و
`tests/playback_test.zig` و`tests/resampler_test.zig`. ولا يعمل تعريف اختبار إلا
عندما ينتمي ملفه إلى الوحدة الجذرية لإحدى تلك الخطوات. وتحتوي الوحدة الجذرية
للصوت أيضًا `wav.zig` و`flac.zig`، ولهذا تعمل اختباراتهما. وتعريفات ثلاثة عشر
تعيش في وحدات لا تبنيها أي خطوة كجذر:

| الملف | التعريفات | الأمر المباشر | النتيجة |
| --- | ---: | --- | --- |
| `src/audio/lrc.zig` | 1 | `zig test src/audio/lrc.zig` | نجح 1 |
| `src/audio/playlist.zig` | 1 | `zig test src/audio/playlist.zig` | نجح 1 |
| `src/audio/player.zig` | 1 | `zig test src/audio/player.zig -lc` | نجح 3، منها اختبارا WAV محسوبان أعلاه |
| `src/audio/pulse.zig` | 1 | `zig test src/audio/pulse.zig -lc` | نجح 1 |
| `src/output_format.zig` | 6 | `zig test src/output_format.zig` | نجح 9، منها ثلاثة اختبارات لمعيد أخذ العينات |
| `src/resampler.zig` | 3 | `zig test src/resampler.zig` | نجح 3 |

تنجح الثلاثة عشر كلها عند تشغيلها مباشرة. ولا يعمل أي منها أثناء
`zig build test`، فانحدار في محلّل LRC أو محلّل قائمة التشغيل أو مساعد الدمج
المتقاطع أو مسار dlopen لـ Pulse أو اختبارات وحدة صيغة الإخراج لن يُفشل CI.
وتتداخل أعداد الصيغة: فالتعريفات الإضافية الفريدة 1 لـ LRC و1 لقائمة التشغيل و1
للدمج المتقاطع و1 لـ Pulse و9 للصيغة، أي 13.

## ما لا يُغطّى

- لا FLAC مغلف بـ Ogg. فحص الحاوية يرفضه، ولا اختبار سلبي يؤكد ذلك الرفض.
- لا ملف FLAC بـ 32 أو 20 أو 12 أو 8 بت. والملفات الستة تغطي 16 بت و24 بت فقط.
- لا ملف يفرض يسار/جانبي أو وسط/جانبي. ولا يُفرض إلا يمين/جانبي. ولا ملف بـ 3
  إلى 8 قنوات.
- لا مجموعة بثوث تالفة: CRC-8 خاطئ، وCRC-16 خاطئ، وإطار مقتطع، وكتلة بيانات
  وصفية متضخمة، ورقم إطار UTF-8 غير صالح، وMD5 غير مضبوط، لا تُجرَّب.
- لا اختبار يؤكد أن `md5_ok` يصبح false لملف مُعبث به.
- تتخطى اختبارات المطابقة بدلًا من الفشل عند غياب `flac` أو `ffmpeg`، ويثبّت CI
  الأداتين، فالتخطي مرئي في السجل فقط.
- لا اختبار عشوائي (fuzzing) لفاكّ الترميز ولا للمحلّلات.
- لا اختبار تفاعلي آلي. فالواجهة، ومصبّ صوت Phantom، والاحتياطي بين الأجهزة،
  ونقص التشغيل، وترقية المسار، تُفحص فقط بتشغيل المشغّل يدويًا.
- لا اختبار لتوقيت الكلمات مقابل ساعة التشغيل. واختبار وحدة LRC يغطي التحليل
  و`lineAt`، وهو غير موصول بـ `zig build test`.
- لا اختبار لمسار العرض في `main.zig`. ولذلك يقع قصّ 24 بت الموصوف أعلاه خارج
  المجموعة.
- لا اختبار أداء ولا ذاكرة ولا تحمّل طويل. ولا مصفوفة CI تتجاوز Ubuntu 24.04
  x86_64.

</div>
