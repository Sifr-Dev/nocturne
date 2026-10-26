# Verification

**English** | [العربية](ar/verification.md)

This page records what was run, on which host, and what the results were. It also lists the checks that do not exist, so the gaps are visible.

## Host and tools

| Item | Value |
| --- | --- |
| Kernel | Linux 7.3.6-zen1-1-zen x86_64 |
| CPU | AMD Ryzen 7 7435HS, 16 threads |
| Zig | 0.17.1 |
| flac | 1.5.0 |
| ffmpeg | n9.1 |
| Temporary directory | `/home/sifr/.cache/nocturne-tmp` |

The build commands were serialised through `/home/sifr/Workspaces/negative-build/bin/with-build-lock` on this host. The commands below are the underlying Zig and player commands.

## Build

```sh
zig build
zig build -Doptimize=ReleaseSafe
zig build dist -Doptimize=ReleaseSafe
zig build standalone
```

All four exited 0. `zig build` fetched Phantom 0.2.0 at commit `cfc3684` from the pin in `build.zig.zon`. The ReleaseSafe and dist builds produced `zig-out/bin/nocturne`. `zig build standalone` printed:

```text
STANDALONE_OK: system libraries only, no Phantom at runtime
```

`ldd` on the binary reported `libm.so.6`, `libc.so.6` and `ld-linux-x86-64.so.2`. `readelf -d` reported those three `NEEDED` entries and no framework library.

## Test suite

```sh
zig build test --summary all
```

Result: 26 of 26 tests passed, exit 0.

The two FLAC conformance tests skip with `AUDIO_FLAC_SKIP` when `flac` or `ffmpeg` is missing, so the suite passes without decoding anything on a machine without those tools. On this host both were present, and the `FLAC_BITEXACT_OK` lines in the test output confirm that all six fixtures were encoded, decoded and compared.

| Suite | Step | Tests | Content |
| --- | --- | --- | --- |
| Audio | `test-audio` | 4 | two FLAC conformance tests, two WAV round-trip tests |
| Playback | `test-playback` | 5 | fixed-format conversion bounds and channel handling |
| Format | `test-format` | 17 | deterministic resampling and output-format conversion |

### Audio, 4 tests

1. `flac decoder bit-exact vs flac+ffmpeg CLI fixtures (bps/rates/channels/levels)`
2. `flac right/side channel assignment is bit-exact`
3. `wav write/read roundtrip 16-bit stereo`
4. `wav write/read roundtrip 24-bit`

### Playback, 5 tests

1. `playback conversion duplicates mono into a bounded stereo buffer`
2. `playback conversion retains stereo sample order`
3. `unsupported multichannel playback is rejected before allocating a stereo buffer`
4. `a 48 kHz source is resampled to the 44.1 kHz playback format`
5. `a 96 kHz multichannel source is still rejected after rate conversion is available`

### Format, 17 tests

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

## Decoder conformance

The audio test generates WAV fixtures from a deterministic signal, encodes each one with the reference `flac` encoder, decodes the FLAC with `ffmpeg` to signed 32-bit little-endian, decodes the same file with Nocturne, and compares every sample after alignment. A single mismatch fails the test.

| Fixture | Rate | Channels | Bits | Samples | Mismatches | MD5 |
| --- | ---: | ---: | ---: | ---: | ---: | --- |
| `s16_44k_st` | 44100 | 2 | 16 | 44100 | 0 | ok |
| `s24_48k_st` | 48000 | 2 | 24 | 48000 | 0 | ok |
| `s16_96k_mono` | 96000 | 1 | 16 | 48000 | 0 | ok |
| `s24_44k_st` | 44100 | 2 | 24 | 44100 | 0 | ok |
| `s16_8k_mono` | 8000 | 1 | 16 | 4000 | 0 | ok |
| `s16_44k_st_l8` | 44100 | 2 | 16 | 88200 | 0 | ok |

The separate right/side test forces channel assignment 9 with a strongly asymmetric stereo signal and compares 80000 samples. Result: 0 mismatches, MD5 ok.

## Real-file verification

A four-file corpus was generated with system tools:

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

The decoder was then compared against `ffmpeg` for every sample:

```sh
zig build verify -Dmusic-dir=/home/sifr/.cache/nocturne-tmp/flac-corpus
```

Output:

```text
VERIFY_OK mono96.flac samples=192000 ch=1 bps=16 rate=96000 md5_ok=true
VERIFY_OK quiet24.flac samples=176400 ch=2 bps=24 rate=44100 md5_ok=true
VERIFY_OK tone16.flac samples=176400 ch=2 bps=16 rate=44100 md5_ok=true
VERIFY_OK tone24.flac samples=192000 ch=2 bps=24 rate=48000 md5_ok=true
VERIFY_SUMMARY checked=4 exact=4
```

The same corpus through the probe:

```sh
zig build probe -Dmusic-dir=/home/sifr/.cache/nocturne-tmp/flac-corpus
```

```text
COLLECTION_SUMMARY files=4 ok=4 failed=0 md5_bad=0 md5_unset=0
```

### Reference decoder cross-check

Nocturne was compared against `ffmpeg`. To confirm that `ffmpeg` is a valid reference here, each FLAC was also decoded with `flac -d --force-raw-format --endian=little --sign=signed` and compared with the `ffmpeg` `s32le` output after sign extension. The two reference decoders agreed on every sample of all four files (`ref_decoders_differ=0`). Nocturne therefore matches both reference decoders byte for byte on this corpus.

## Render path

```sh
./zig-out/bin/nocturne /home/sifr/.cache/nocturne-tmp/demo --render-wav /home/sifr/.cache/nocturne-tmp/render.wav
```

The directory held two stereo 44.1 kHz tracks (`tone16.flac`, 16-bit, and `quiet24.flac`, 24-bit). Output:

```text
NOCTURNE_LIB dir=/home/sifr/.cache/nocturne-tmp/demo tracks=2
NOCTURNE_RENDER_OK tracks=2 samples=176400 rate=44100 out=/home/sifr/.cache/nocturne-tmp/render.wav
```

`ffprobe` reported `pcm_s16le`, 44100 Hz, two channels, duration 2.000000. The render is 176400 interleaved samples, which is 88200 frames, the expected result of two 2-second tracks with a 2-second crossfade.

The render path has a defect on sources wider than 16 bits. `src/main.zig` clamps raw sample values to 32767 instead of normalising by the source bit depth. In this run, 128080 of 176400 output samples reached full scale and the peak was 32767. A 24-bit track therefore clips in `--render-wav`. The interactive path does normalise by bit depth and is not affected.

## Tests that exist but are not in `zig build test`

`zig build test` builds three test roots: `src/audio/audio_test.zig`, `tests/playback_test.zig` and `tests/resampler_test.zig`. A test declaration runs only when its file belongs to the root module of one of those steps. The audio root module also contains `wav.zig` and `flac.zig`, which is why their tests run. Thirteen declarations live in modules that no step builds as a root:

| File | Declarations | Direct command | Result |
| --- | ---: | --- | --- |
| `src/audio/lrc.zig` | 1 | `zig test src/audio/lrc.zig` | 1 passed |
| `src/audio/playlist.zig` | 1 | `zig test src/audio/playlist.zig` | 1 passed |
| `src/audio/player.zig` | 1 | `zig test src/audio/player.zig -lc` | 3 passed, including two WAV tests already counted above |
| `src/audio/pulse.zig` | 1 | `zig test src/audio/pulse.zig -lc` | 1 passed |
| `src/output_format.zig` | 6 | `zig test src/output_format.zig` | 9 passed, including three resampler tests |
| `src/resampler.zig` | 3 | `zig test src/resampler.zig` | 3 passed |

All thirteen pass when run directly. None of them run during `zig build test`, so a regression in the LRC parser, the playlist parser, the crossfade helper, the Pulse dlopen path or the output-format unit tests would not fail CI. The format figures overlap: the unique additional declarations are 1 LRC, 1 playlist, 1 crossfade, 1 Pulse and 9 format, which is 13.

## Not covered

- No Ogg-encapsulated FLAC. The container check rejects it, and no negative test asserts the rejection.
- No 32-bit, 20-bit, 12-bit or 8-bit FLAC fixture. The six fixtures cover 16-bit and 24-bit only.
- No forced left/side or mid/side fixture. Only right/side is forced. No 3 to 8 channel fixture.
- No corrupted-stream suite: bad CRC-8, bad CRC-16, truncated frame, oversized metadata block, invalid UTF-8 frame number, and unset MD5 are not exercised.
- No test asserts that `md5_ok` becomes false for a tampered file.
- The conformance tests skip instead of failing when `flac` or `ffmpeg` is absent, and CI installs both tools, so the skip is visible only in the log.
- No fuzzing of the decoder or the parsers.
- No automated interactive test. The UI, the Phantom audio sink, device fallback, underruns and track promotion are checked only by running the player by hand.
- No lyric timing test against the playback clock. The LRC unit test covers parsing and `lineAt`, and it is not wired into `zig build test`.
- No test of the `main.zig` render path. The 24-bit clipping described above is therefore outside the suite.
- No performance, memory or long-duration soak test. No CI matrix beyond Ubuntu 24.04 x86_64.
