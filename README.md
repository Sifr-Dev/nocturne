# Nocturne

<p align="center"><img src="assets/brand/product.svg" alt="Nocturne" width="64" height="64"></p>

**English** | [العربية](README.ar.md)

An offline music player for local FLAC libraries. It decodes FLAC from zero, reads synchronized lyrics, plays through the local audio service, and renders mixes to WAV. It runs on Linux, draws its interface with Phantom, and never opens a network connection.

<p>
  <a href="https://github.com/Sifr-Dev/nocturne/actions/workflows/ci.yml"><img alt="CI" src="https://github.com/Sifr-Dev/nocturne/actions/workflows/ci.yml/badge.svg"></a>
  <img alt="Zig 0.17.1" src="https://img.shields.io/badge/ZIG-0.17.1-ffb86b?logo=zig&logoColor=white">
  <img alt="Tests: 26 passing" src="https://img.shields.io/badge/TESTS-26_PASSING-39c5cf">
  <img alt="License: MIT" src="https://img.shields.io/badge/LICENSE-MIT-2ea043">
</p>

## What it is

Nocturne plays native FLAC files from a directory or an M3U/M3U8 playlist. It decodes each track in-process, converts it to 44.1 kHz 16-bit stereo, and sends it to the local audio service through Phantom's `phantom-audio` sink. The FLAC decoder, resampler, playlist parser, lyric parser and crossfade live in this repository. There is no libFLAC, no GStreamer, no FFmpeg at runtime, and no Phantom runtime: the framework modules are compiled into the binary.

The same binary can render the mix to a 16-bit WAV without an audio server. That is the path used to check playback behavior on machines without sound.

## Who it is for

- Linux users with a local FLAC collection who want a small native player and no library service.
- People reading a FLAC decoder that is small enough to follow, starting from a bit reader.
- Anyone who wants timed lyrics from an adjacent `.lrc` file or from the `LYRICS` Vorbis comment without a database.

It is not a streaming client, a tag editor, a library manager, or a cross-platform player.

## The FLAC decoder

`src/audio/flac.zig` is a native FLAC decoder written from the bitstream up. It parses STREAMINFO and VORBIS_COMMENT metadata, frame headers with CRC-8, and subframes in CONSTANT, VERBATIM, FIXED(0-4) and LPC(1-32) form with Rice-coded residuals and wasted bits. It reverses independent, left/side, right/side and mid/side channel assignments, checks the frame CRC-16, and compares the STREAMINFO MD5 with the decoded samples.

It handles 8, 12, 16, 20 and 24-bit samples, one to eight channels, and the sample-rate codes defined by RFC 9639. Unsupported input returns a named error such as `NotFlac`, `Crc16Mismatch` or `InvalidLpcPrecision` instead of producing guessed audio. Native FLAC only: Ogg-encapsulated FLAC is rejected at the container check.

The decoder is checked against the reference tools on generated fixtures. `zig build test-audio` generates WAV fixtures, encodes them with `flac`, decodes the result with `ffmpeg` and with Nocturne, and compares every sample. `zig build verify` does the same for a directory of real files. Details and counts are in [Verification](docs/verification.md).

## Synchronized lyrics

For each track Nocturne looks for a sidecar named `<track>.lrc`, then for a `LYRICS` entry in the FLAC VORBIS comment. The parser accepts `[mm:ss.xx]` and `[hh:mm:ss.xx]` timestamps, keeps multiple timestamps on one line, skips metadata tags such as `[ti:]`, and sorts the result by time.

During playback the active line is the last line whose timestamp is at or before the current output position. The lyric pane shows a three-line window around that line. Timing comes from the playback clock in output frames at 44.1 kHz, not from the source file, so a resampled track stays aligned with what is audible. There is no offset control and no handling for untimed lyrics: an LRC file without timestamps yields an empty lyric pane.

## Build

Nocturne pins Zig 0.17.1 in `build.zig.zon` and builds against Phantom 0.2.0 at commit `b4aed7a`. `zig build` fetches that package over `git+https`, compiles it into the binary, and installs `zig-out/bin/nocturne`. A Wayland compositor is needed for the window; PulseAudio or PipeWire's PulseAudio service is needed for sound. The differential decoder tests also need the `flac` and `ffmpeg` command-line tools.

```sh
git clone https://github.com/Sifr-Dev/nocturne.git
cd nocturne
zig build
zig build test --summary all
```

## Quick start

```sh
./zig-out/bin/nocturne /path/to/music
./zig-out/bin/nocturne /path/to/music --render-wav mix.wav
```

A directory is scanned for `.flac` entries in that directory; subdirectories are ignored. A `.m3u` or `.m3u8` path is read as a playlist, with `#EXTINF` titles and relative entries resolved against the playlist directory. Space pauses and resumes, `n` and `p` move to the next and previous track, and Escape quits. The window also has transport buttons, a volume slider and a crossfade slider.

The render command writes 16-bit PCM WAV at the first track's sample rate and needs neither a compositor nor an audio server.

Run on the build host: `zig build`, `zig build test --summary all` with 26 of 26 tests passing, `zig build verify -Dmusic-dir=...` on a four-file corpus with `checked=4 exact=4`, `zig build -Doptimize=ReleaseSafe`, `zig build standalone`, and the `--render-wav` path on a two-track directory. The render produced `pcm_s16le`, 44100 Hz, two channels and 2.000 s. Interactive playback needs a running Wayland compositor and audio service, and was not exercised in that environment.

## What it does not do

- FLAC is the only playback format. MP3, AAC, Opus, Vorbis and WAV are not decoded. The WAV reader and writer exist for fixtures and renders. Ogg-encapsulated FLAC is not supported.
- Gapless playback is not implemented or claimed. The crossfade is a linear overlap of the current and next track. The resampler produces a filter tail, and the player does not attempt sample-accurate album sequencing.
- Output is fixed at 44.1 kHz, 16-bit, stereo. There is no bit-perfect mode, exclusive device access, dithering, or device format negotiation. Sources with more than two channels are rejected.
- Library management is minimal: one flat directory, no recursion, `.flac` files only, and no database, search, sort control, cover art, tag editing, ratings or play history.
- There is no seek, shuffle or repeat. Transport is previous, next, play/pause, volume and crossfade.
- A whole track is decoded into memory before playback. `flac.decodeFile` refuses files larger than 512 MiB.
- Lyrics require timestamps. Untimed text and LRC metadata alone produce an empty lyric pane. There is no lyric offset editor.
- The offline WAV render is 16-bit at the first track's rate and does not normalise sources wider than 16 bits, so 24-bit input clips in that path.
- Linux only. The interface uses Wayland, and the audio sink uses PulseAudio, PipeWire or ALSA.

## Documentation

- [Architecture](docs/architecture.md): playback pipeline, decoder layout, lyric timing.
- [Verification](docs/verification.md): test inventory, decoder conformance, coverage gaps.
- [Limits](docs/limits.md): formats, output, library and memory constraints.
- [Arabic editions](docs/ar/): the three documents above, one page per English page.

<p align="center"><picture><source media="(prefers-color-scheme: light)" srcset="assets/brand/lockup-horizontal-light.svg"><img src="assets/brand/lockup-horizontal-dark.svg" alt="Sifr" width="240"></picture><br><sub><a href="https://sifr.is-a.dev/p/nocturne/">Nocturne</a> · part of <a href="https://sifr.is-a.dev">Sifr</a> · <a href="assets/brand/README.md">Brand assets</a></sub></p>

## Licence

MIT. Copyright (c) 2026 Mohamed Salahy. See [LICENSE](LICENSE).
