const std = @import("std");
const c = @import("c_libs.zig");

pub fn main() !void {
    const sample_rate: f32 = 44100.0;
    const duration_sec = 10;
    const num_samples = @as(usize, @intFromFloat(sample_rate)) * duration_sec;

    var gpa = std.heap.DebugAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    // Allocate and zero-initialize the sample buffer
    const samples = try allocator.alloc(f32, num_samples);
    defer allocator.free(samples);
    @memset(samples, 0.0);

    // 1. Generate a pure 440 Hz tone
    addSineWave(samples, 440.0, 0.4, sample_rate);

    // 2. Mix in a high-frequency 8000 Hz tone for the FIR filter to remove
    addSineWave(samples, 8000.0, 0.4, sample_rate);

    try writeWav("output.wav", samples, 44100);
    std.debug.print("Saved output.wav\n", .{});
}

/// Adds a pure sine wave into `buffer` (accumulates so you can layer multiple tones).
fn addSineWave(buffer: []f32, freq_hz: f32, amplitude: f32, sample_rate: f32) void {
    const two_pi = 2.0 * std.math.pi;

    for (buffer, 0..) |*sample, n| {
        const t: f32 = @as(f32, @floatFromInt(n)) / sample_rate;
        sample.* += amplitude * @sin(two_pi * freq_hz * t);
    }
}

fn writeWav(filename: [:0]const u8, samples: []const f32, sample_rate: u32) !void {
    var format = c.drwav_data_format{
        .container = c.drwav_container_riff,
        .format = c.DR_WAVE_FORMAT_IEEE_FLOAT, // Matches Zig's f32 directly
        .channels = 1, // Mono
        .sampleRate = sample_rate,
        .bitsPerSample = 32,
    };

    var wav: c.drwav = undefined;
    if (c.drwav_init_file_write(&wav, filename.ptr, &format, null) == c.DRWAV_FALSE) {
        return error.WavInitFailed;
    }
    // Always uninit to flush the WAV header byte counts to disk!
    defer _ = c.drwav_uninit(&wav);

    const frames_written = c.drwav_write_pcm_frames(&wav, samples.len, samples.ptr);
    if (frames_written != samples.len) {
        return error.WavWriteIncomplete;
    }
}
