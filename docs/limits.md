# Limits

**English** | [العربية](ar/limits.md)

Nocturne is deliberately small. This page states what it does not handle, so the boundary is explicit rather than discovered at runtime.

## Formats

| Area | Limit |
| --- | --- |
| Playback codecs | Native FLAC only |
| Other codecs | MP3, AAC, Opus, Vorbis and WAV are not decoded |
| FLAC container | Native FLAC only; Ogg-encapsulated FLAC is rejected |
| Leading tags | A file whose first bytes are not `fLaC`, including a FLAC file with an ID3v2 tag in front, is rejected as `NotFlac` |
| Metadata | STREAMINFO and VORBIS_COMMENT are parsed; other blocks are skipped |
| Bit depth | 8, 12, 16, 20 and 24-bit streams are supported |
| Channels | The decoder accepts 1 to 8 channels; playback accepts 1 or 2 |
| Sample rate | Frame-header rate codes from RFC 9639; the resampler accepts rates up to 1 MHz |
| File size | `flac.decodeFile` refuses files larger than 512 MiB |
| Integrity | CRC-8, CRC-16 and the STREAMINFO MD5 are checked where present |

The WAV reader and writer exist for test fixtures, offline renders and sidecar text loading. WAV is not a playback input.

## Output and playback

- The interactive output format is fixed: 44100 Hz, 16-bit, stereo, signed little-endian. There is no device format negotiation.
- There is no bit-perfect mode, exclusive or hog mode, integer passthrough, or dithering. Sources at other rates are resampled; sources above 16-bit are rounded to 16-bit.
- A source with more than two channels is rejected with `UnsupportedPlaybackChannels`. It is not downmixed.
- Gapless playback is not implemented or claimed. The crossfade is a linear overlap, two seconds by default, and the resampler has a filter tail. No test asserts sample-accurate album sequencing.
- The player can pause, resume, go to the previous or next track, change volume, and change the crossfade length. It cannot seek, shuffle, repeat, or set an output device.
- Volume and crossfade are not persisted. They return to their defaults on the next start.
- The audio sink is opened with `dlopen` through `phantom-audio`: PulseAudio or PipeWire's PulseAudio service first, then ALSA. If no sink opens, playback continues with no audible output and a `NOCTURNE_AUDIO_FALLBACK` line on stderr.

## Library and playlists

- A directory argument is read as a flat list. Subdirectories are ignored, and only names ending in `.flac` are collected.
- There is no database, index, watch mode, search, filter, sort control, ratings, play count or play history. The list is sorted by filename.
- The UI list is capped at 512 entries. A larger directory is scanned, but only the first 512 sorted entries are shown.
- M3U and M3U8 files are read, including `#EXTINF` titles and relative paths resolved against the playlist directory. Playlists are not written.
- A playlist entry that is not a readable FLAC logs `NOCTURNE_TRACK_UNAVAILABLE` and is skipped when selected. URLs are kept as written by the parser, but the decoder opens local paths only.
- Tags used by the interface are `TITLE`, `ARTIST` and `LYRICS`. Embedded cover art, album, year, track number and ReplayGain are not displayed or applied.

## Memory

- A track is read and decoded in full before playback. There is no streaming or memory-mapped decode.
- Samples are held as `i64`, eight bytes per sample. A ten-minute 44.1 kHz stereo track holds 52,920,000 samples, about 404 MiB for the sample array alone, before the arena, the decoded file buffer and the 16-bit playback buffer.
- The player keeps the current track and preloads the next one, so two decoded tracks can be resident at once.
- `player.loadTrack` additionally copies samples to `f64`, so the render path holds both the `i64` decode and an `f64` copy.
- The 512 MiB input cap does not bound peak memory. A file within the cap can still exhaust memory once decoded.

## Lyrics

- Only timestamped LRC is used. The accepted forms are `[mm:ss.xx]` and `[hh:mm:ss.xx]`.
- A sidecar named `<track>.lrc` takes precedence over the `LYRICS` VORBIS comment.
- LRC metadata tags are skipped. A file with metadata and no timestamps produces no lines.
- There is no offset control, no sync adjustment, no karaoke word timing, no translation line, and no lyric editor.
- The active line is found by a linear scan of the sorted line array on each UI frame.
- Timing is derived from the output frame counter at 44.1 kHz. It is not derived from the source sample rate and it does not compensate for the resampler filter.

## Offline WAV render

- The render writes 16-bit PCM at the first track's sample rate and channel count.
- It does not resample. Tracks at different rates are mixed as if they shared the first track's rate.
- It requires every track to have the same channel count. A mismatch returns `ChannelMismatch`.
- The crossfade is fixed at two seconds.
- It does not normalise by the source bit depth. A 24-bit source clips because raw values are clamped to 32767. The interactive path is not affected because it normalises before quantising.
- There is no range selection, no per-track output, and no metadata in the WAV.

## Platform and integration

- Linux only. The code uses `std.os.linux` directly for directory reads, process control and timing.
- The interface requires Wayland through Phantom. There is no X11, macOS or Windows build.
- There is no network code, no streaming, no remote metadata, no scrobbling and no telemetry.
- There is no configuration file, no command-line help text, and no plugin system.
- The verification corpus is generated locally and is not distributed with the repository. The `verify` and `probe` steps need a directory supplied with `-Dmusic-dir`.
