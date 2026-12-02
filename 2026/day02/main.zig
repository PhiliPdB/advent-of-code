const std = @import("std");

const Color = enum {
    Red,
    Orange,
    Yellow,
    Green,
    Blue,
    Violet,

    fn fromChar(c: u8) @This() {
        return switch (c) {
            'r' => .Red,
            'o' => .Orange,
            'y' => .Yellow,
            'g' => .Green,
            'b' => .Blue,
            'v' => .Violet,
            else => @panic("Invalid color character"),
        };
    }

    fn distance(self: @This(), next: @This()) u8 {
        const self_value: i8 = @intCast(@backingInt(self));
        const next_value: i8 = @intCast(@backingInt(next));

        const diff = next_value - self_value;
        return @intCast(if (diff <= 0) 6 + diff else diff);
    }
};

pub fn main(init: std.process.Init) !void {
    // Program setup
    const io = init.io;
    // Get a writer for stdout
    var stdout_writer = std.Io.File.stdout().writer(io, &.{});
    const stdout = &stdout_writer.interface;

    //
    // Solving
    //

    const input = std.mem.trim(u8, @embedFile("input.txt"), "\n");
    var current_color = Color.Red;

    var instructions_left: [6]u32 = @splat(0);

    var part1_total_distance: u32 = 0;
    for (input) |c| {
        const next_color = Color.fromChar(c);
        instructions_left[@backingInt(next_color)] += 1;

        part1_total_distance += current_color.distance(next_color);
        current_color = next_color;
    }

    try stdout.print("[Part 1] Total distance: {}\n", .{part1_total_distance});

    current_color = Color.Red;
    var part2_total_distance: u32 = 0;
    while (true) {
        var next_color: Color = undefined;
        var max_distance: u8 = 0;

        var no_instructions_left = true;

        for (0..6) |color_int| {
            if (instructions_left[color_int] == 0) {
                continue;
            }

            no_instructions_left = false;

            const color: Color = @fromBackingInt(@intCast(color_int));
            const distance = current_color.distance(color);
            if (distance > max_distance) {
                max_distance = distance;
                next_color = color;
            }
        }

        if (no_instructions_left) {
            break;
        }

        part2_total_distance += max_distance;
        instructions_left[@backingInt(next_color)] -= 1;
        current_color = next_color;
    }

    try stdout.print("[Part 2] Total distance: {}\n", .{part2_total_distance});
}
