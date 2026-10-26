# Architecture

**English** | [العربية](ar/architecture.md)

Nocturne is one Zig executable. `src/main.zig` is the entry point, `src/audio/` holds the decoder and the audio helpers, and `src/resampler.zig` with `src/output_format.zig` forms the `format` module. Phantom and `phantom-audio` are build-time package dependencies pinned in `build.zig.zon`; their modules are compiled into the binary. `zig build standalone` checks that the executable needs only libc, libm and the ELF loader.

## Process shape

There are two threads. The Phantom runtime loop owns the window and runs `App.onFrame`; the audio thread runs `App.audioThreadMain` and starts on the first frame, not at process start. Shared state lives in `App.shared` behind a spin mutex. A decoded track is published as a byte slice and never mutated afterwards. Track promotion and buffer replacement happen under the lock. The application uses the page allocator; each decoded track owns an arena that is released as a unit.

## Playback pipeline

```text
argv
  |
  +-- directory -> scanLibrary()
  |     entries ending .flac, no recursion, sorted by display name
  |
  +-- .m3u / .m3u8 -> playlist.parse()
  |     #EXTINF title, relative paths against the playlist directory
  |
  v
flac.decodeFile()
  -> Decoded { sample_rate, channels, bits_per_sample, samples: []i64, comments }
  |
  v
convertToPlaybackFormat()
  -> 44100 Hz, stereo, signed 16-bit little-endian
     validate 1 or 2 channels and the declared bit depth
     normalise i64 samples to f64 in [-1, 1]
     resample when the source rate is not 44100
     duplicate mono, keep stereo order
     quantise to i16, round to nearest, no dither
  |
  v
audio thread
  1024-frame chunks -> volume -> linear crossfade with the next track
  |
  v
phantom-audio sink
  Pulse/PipeWire first, then ALSA, opened with dlopen
```

The target format is the constant `output_format.playback_format`. Because every track is converted before it reaches the audio thread, the sink opens once and the stream format never changes between tracks or during a crossfade.

### Source selection

`scanLibrary` reads the named directory with `getdents64`, keeps entries whose names end in `.flac`, ignores subdirectories, sorts by the display name (the filename without `.flac`), and stores the joined path. The UI builds its list from at most 512 entries, while the engine keeps the full scan.

A `.m3u` or `.m3u8` argument is parsed as text. Lines beginning with `#` are comments, except `#EXTINF:<seconds>,<title>` which supplies the display title. Blank lines are ignored. Absolute paths and strings containing `://` are kept as written; relative paths are joined to the playlist directory. The decoder still receives every entry, so a non-FLAC or unreachable entry fails at open time rather than being filtered.

The first non-option argument selects the directory or playlist. `--render-wav OUT` switches to headless rendering. With no path, the library directory is `/tmp/opencode/nocturne-lib`.

### Decode and conversion

`flac.decodeFile` reads the whole file through `wav.readFileAll`, which caps the read at 512 MiB, then decodes it into interleaved `i64` samples. The source rate, channel count and bit depth come from STREAMINFO and from the frame headers.

`output_format.convert` validates the source format, normalises each sample against the source bit depth, sends the stream through `resampler.Resampler`, and quantises to signed 16-bit. A 44.1 kHz 16-bit stereo source takes the identity path and reaches the sink byte for byte. Mono is duplicated into both channels. A source with more than two channels is rejected with `UnsupportedPlaybackChannels` before any output buffer is allocated.

The resampler evaluates output frame `m` at the exact rational input position `m * source_rate / target_rate`. It uses a 97-tap Blackman-Harris windowed sinc with a passband edge at 0.90625 of the target Nyquist frequency, a phase table for denominators up to 4096, and per-phase DC-gain normalisation. Equal rates bypass the filter. Chunk boundaries do not change the output because each position is derived from the output index alone.

### Playback and crossfade

The audio thread opens the Phantom sink at 44100 Hz, stereo, `s16le`, then loops in 1024-frame chunks. For each chunk it reads the current track, applies the volume, and, when the chunk reaches the crossfade region, mixes the next track with gain `(frame + 1) / overlap`. The overlap is `crossfade_s * 44100` frames, clamped by the lengths of the two tracks. When the current track ends, the preloaded next track becomes current and the following track is decoded in advance.

The UI thread does not seek. It applies a library selection as a track change, and the buttons and keys map to previous, next and play/pause. Volume and crossfade sliders write directly to the shared state. Escape requests a quit; the audio thread drains and closes the sink before the process exits.

### Offline render

The render path bypasses the audio sink. It loads every selected track through `player.loadTrack`, which converts decoded integers to `f64` raw values, crossfades consecutive tracks with a fixed two-second overlap, clamps the mix to `[-32767, 32767]`, and writes a 16-bit WAV at the first track's sample rate and channel count.

This path does not resample, does not normalise by the source bit depth, and requires every track to have the same channel count. It is a verification and headless path, not the interactive mixer.

## FLAC decoder structure

`src/audio/flac.zig` is a single-file decoder with no external FLAC library. It reads native FLAC as defined by RFC 9639.

### Bit reader and metadata

`BitReader` walks the file most-significant bit first and exposes `readBits`, `readSigned`, `readUnary` and byte alignment. `decode` checks the `fLaC` marker, then walks metadata blocks. STREAMINFO supplies the sample rate, channel count, bit depth, total sample count and MD5. VORBIS_COMMENT is parsed into key/value pairs with uppercase keys. Other metadata blocks are skipped by length.

### Frame parsing

`parseFrameHeader` checks the 14-bit sync code, reads the blocking strategy, block-size code, sample-rate code, channel assignment, bit-depth code and the UTF-8 coded frame or sample number. It validates the header CRC-8 before returning. Blocks are limited to 65536 samples, and a frame whose channel count disagrees with STREAMINFO is rejected.

Each subframe starts with a zero pad bit, a six-bit type, and an optional wasted-bits count. The decoder handles CONSTANT, VERBATIM, FIXED orders 0 to 4, and LPC orders 1 to 32. FIXED and LPC subframes read Rice-coded residuals: two bits of method (four-bit or five-bit parameters), a four-bit partition order, per-partition parameters, escape partitions, and zigzag-decoded residuals. Predictor arithmetic uses wrapping operations because FLAC defines it modulo the sample width.

Channel assignments 0 to 7 are independent channels. Assignments 8, 9 and 10 are left/side, right/side and mid/side. In each case the side slot carries one extra bit of sample depth, and the decoder reverses the transform after all subframes are read.

After the subframes the reader aligns to a byte boundary, checks the frame CRC-16, and advances past it. Output is truncated to the STREAMINFO total sample count when the final frame is padded. The MD5 is computed over the decoded samples sign-extended to whole bytes; the stream is accepted when the big-endian digest matches, with a little-endian fallback reported through `md5_ok`.

### Error policy

Unsupported or malformed input returns a specific error rather than silence or guessed samples: `NotFlac` for a missing marker, `Crc8Mismatch` and `Crc16Mismatch` for integrity failures, `InvalidLpcPrecision`, `InvalidResidualMethod`, `InvalidPartition`, `InvalidWasted`, and related names for structural failures. Trailing bytes that do not form a frame end the decode; a frame that claims more samples than STREAMINFO is truncated to the declared total.

Native FLAC is the only container. Ogg-encapsulated FLAC has no `fLaC` marker at byte zero and is rejected as `NotFlac`.

## Lyric timing

`loadS16` resolves lyrics for a track in two steps. It first opens `<track>.lrc`, the sidecar formed by replacing `.flac` with `.lrc`. If that file is absent or yields no lines, it reads the `LYRICS` VORBIS comment from the decoded track.

`lrc.parse` reads one line at a time and consumes leading bracketed timestamps. It accepts `[mm:ss.xx]` and `[hh:mm:ss.xx]`, where the fraction is up to three digits and is right-padded. A line may carry several timestamps, in which case the same text is emitted once per timestamp. A bracket that is not a timestamp, such as `[ti:...]`, ends timestamp parsing for that line, and lines without at least one timestamp are skipped. The resulting slice is sorted by `time_ms`.

`lrc.lineAt` returns the index of the last line whose timestamp is less than or equal to the playback position in milliseconds. The lyric pane derives that position from `frames_played` at the output rate, so it follows the mixed stream at 44.1 kHz rather than the source clock. It displays a three-line window around the active index and highlights that index. There is no offset adjustment, no per-line fade, and no fallback for untimed text: a sidecar with metadata but no timestamps produces an empty slice and the pane shows its no-lyrics label.

## Module map

| Path | Role |
| --- | --- |
| `src/main.zig` | CLI, library scan, UI, audio thread, offline render |
| `src/audio/flac.zig` | Native FLAC decoder |
| `src/audio/lrc.zig` | LRC parser and active-line lookup |
| `src/audio/playlist.zig` | M3U/M3U8 parser |
| `src/audio/player.zig` | Track loading, linear crossfade, WAV render helper |
| `src/audio/wav.zig` | RIFF/WAVE reader and writer |
| `src/audio/pulse.zig` | Legacy PulseAudio-simple output, not on the playback path |
| `src/resampler.zig` | Rational-position resampler |
| `src/output_format.zig` | Format validation, normalisation, quantisation |
| `tools/check-standalone.sh` | ELF dependency check for the shipped binary |
