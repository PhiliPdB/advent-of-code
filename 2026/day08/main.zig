const std = @import("std");

fn extend_seed(allocator: *const std.mem.Allocator, seed: []const u8, step: u32) ![]const u8 {
    const new_length = seed.len + step;
    const new_seed = try allocator.alloc(u8, new_length);
    @memcpy(new_seed[0..seed.len], seed);

    for (0..step) |i| {
        new_seed[seed.len + i] = seed[step + step - i - 2];
    }

    return new_seed;
}

fn triangle(n: u64) u64 {
    return n * (n + 1) / 2;
}

fn triangular_root(n: u64) u64 {
    return (std.math.sqrt(8 * n + 1) - 1) / 2;
}

fn get_password_char(seed: []const u8, index: u64) u8 {
    if (index < seed.len) {
        return seed[index];
    }

    const step = triangular_root(index - seed.len);
    const new_index = step + step - (index - seed.len - triangle(step));

    return get_password_char(seed, new_index);
}

pub fn main(init: std.process.Init) !void {
    // Program setup
    const io = init.io;
    // Get a writer for stdout
    var stdout_writer = std.Io.File.stdout().writer(io, &.{});
    const stdout = &stdout_writer.interface;

    // Allocator stuff
    var arena = std.heap.ArenaAllocator.init(std.heap.page_allocator);
    defer arena.deinit();
    const allocator = &arena.allocator();

    //
    // Solving
    //

    const seed: []const u8 = "smqnhbjc";
    const password_start: u64 = 1531;
    const password_length: u32 = 16;

    var step: u32 = 1;
    var current_seed = seed;
    while (current_seed.len < password_start + password_length) : (step += 1) {
        current_seed = try extend_seed(allocator, current_seed, step);
    }

    try stdout.print(
        "[Part 1] Password: {s}\n",
        .{current_seed[password_start - 1 .. password_start - 1 + password_length]},
    );

    const part2_password_start: u64 = password_start + 100_000_000_000_000;
    try stdout.print("[Part 2] Password: ", .{});
    for (part2_password_start - 1..part2_password_start + password_length - 1) |i| {
        try stdout.print("{c}", .{get_password_char(seed, i)});
    }
    try stdout.print("\n", .{});
}
