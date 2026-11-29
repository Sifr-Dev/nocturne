//! Nocturne's bundled audio modules.
//!
//! These were vendored from the Phantom framework's lineage so the decoder,
//! LRC parsing, M3U playlists, WAV I/O and the crossfade helper keep working
//! offline. Playback output itself now goes through Phantom's `phantom-audio`
//! sink (Pulse/PipeWire first, then ALSA); the vendored `pulse` module is kept
//! for reference but is no longer on the playback path.
pub const wav = @import("audio/wav.zig");
pub const flac = @import("audio/flac.zig");
pub const lrc = @import("audio/lrc.zig");
pub const playlist = @import("audio/playlist.zig");
pub const pulse = @import("audio/pulse.zig");
pub const player = @import("audio/player.zig");