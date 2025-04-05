// nocturne prototype entry point (the music player).
const std = @import("std");
pub fn main() !void {
    var args = std.process.args();
    _ = args.skip();
    const out = std.io.getStdOut().writer();
    if (args.next()) |a| {
        if (std.mem.eql(u8, a, "--version")) {
            try out.print("nocturne 0.1.0-proto\n", .{});
            return;
        }
    }
    try out.print("nocturne: prototype ready\n", .{});
}
