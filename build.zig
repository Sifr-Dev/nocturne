const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const music_dir = b.option([]const u8, "music-dir", "Collection directory for probe/verify") orelse "/home/sifr/Music";

    // Phantom is a build-time package dependency declared in build.zig.zon.
    // The framework modules are compiled into nocturne; there is no Phantom
    // runtime, daemon, or installed filesystem tree.
    //
    // Phantom exposes three modules:
    //   phantom        core runtime, UI, widgets, GPU
    //   phantom-term   terminal server/PTY/VT/grid
    //   phantom-audio  audio output sink
    // Nocturne draws its UI with `phantom` and plays through `phantom-audio`.
    const phantom_dep = b.dependency("phantom", .{ .target = target, .optimize = optimize });
    const phantom = phantom_dep.module("phantom");
    const phantom_audio = phantom_dep.module("phantom-audio");

    const audio = b.createModule(.{
        .root_source_file = b.path("src/audio_api.zig"),
        .target = target,
        .optimize = optimize,
    });
    audio.link_libc = true;

    const format_module = b.createModule(.{
        .root_source_file = b.path("src/format.zig"),
        .target = target,
        .optimize = optimize,
    });

    const app = b.createModule(.{
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    app.link_libc = true;
    app.addImport("phantom", phantom);
    app.addImport("phantom-audio", phantom_audio);
    app.addImport("audio", audio);
    app.addImport("format", format_module);
    const exe = b.addExecutable(.{ .name = "nocturne", .root_module = app });
    b.installArtifact(exe);

    // The shipped binary must depend only on system libraries: Phantom is
    // compiled in, never linked at runtime.
    const standalone = b.addSystemCommand(&.{ "sh", "tools/check-standalone.sh" });
    standalone.addFileArg(exe.getEmittedBin());
    b.step("standalone", "Prove the built binary depends only on system libraries, not Phantom").dependOn(&standalone.step);

    const dist = b.step("dist", "Create the standalone release directory");
    const install_dist = b.addInstallBinFile(exe.getEmittedBin(), "nocturne");
    dist.dependOn(&install_dist.step);

    const run = b.addRunArtifact(exe);
    run.step.dependOn(b.getInstallStep());
    b.step("run", "Run Nocturne").dependOn(&run.step);

    const probe = b.addExecutable(.{
        .name = "nocturne-collection-probe",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tests/collection_probe.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    probe.root_module.link_libc = true;
    probe.root_module.addImport("audio", audio);
    const run_probe = b.addRunArtifact(probe);
    run_probe.addArg(music_dir);
    b.step("probe", "Decode every FLAC in a collection directory").dependOn(&run_probe.step);

    const audio_tests = b.addTest(.{
        .name = "nocturne-audio-tests",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/audio/audio_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    audio_tests.root_module.link_libc = true;
    const run_audio = b.addRunArtifact(audio_tests);
    b.step("test-audio", "Run the independent FLAC differential suite").dependOn(&run_audio.step);

    const playback_tests = b.addTest(.{
        .name = "nocturne-playback-tests",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tests/playback_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    playback_tests.root_module.addImport("app", app);
    playback_tests.root_module.addImport("phantom", phantom);
    playback_tests.root_module.addImport("phantom-audio", phantom_audio);
    playback_tests.root_module.addImport("audio", audio);
    playback_tests.root_module.addImport("format", format_module);
    playback_tests.root_module.link_libc = true;
    const run_playback = b.addRunArtifact(playback_tests);
    b.step("test-playback", "Verify bounded playback format conversion").dependOn(&run_playback.step);

    const format_tests = b.addTest(.{
        .name = "nocturne-format-tests",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tests/resampler_test.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    format_tests.root_module.addImport("format", format_module);
    const run_format = b.addRunArtifact(format_tests);
    b.step("test-format", "Verify deterministic resampling and output-format conversion")
        .dependOn(&run_format.step);

    // One `test` step for the whole app, plus the individual suites above.
    const test_step = b.step("test", "Run the audio, playback and format suites");
    test_step.dependOn(&run_audio.step);
    test_step.dependOn(&run_playback.step);
    test_step.dependOn(&run_format.step);

    // verify — bit-exact comparison of the decoder against ffmpeg on real files.
    const verify = b.addExecutable(.{
        .name = "flac-verify",
        .root_module = b.createModule(.{
            .root_source_file = b.path("tests/flac_verify.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    verify.root_module.link_libc = true;
    verify.root_module.addImport("audio", audio);
    const run_verify = b.addRunArtifact(verify);
    run_verify.addArg(music_dir);
    run_verify.addArg(b.option([]const u8, "filter", "Only verify files whose name contains this") orelse "");
    run_verify.addArg(b.option([]const u8, "limit", "Maximum number of files to verify (0 = all)") orelse "0");
    b.step("verify", "Bit-exact compare decoder output against ffmpeg for given files").dependOn(&run_verify.step);
}
