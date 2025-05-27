// nocturne prototype entry point (the music player).
const std = @import("std");
pub fn main() !void { try std.io.getStdOut().writer().print("nocturne: prototype ready\n", .{}); }
