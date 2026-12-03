const std = @import("std");

const Space = enum {
    Empty,
    Tree,

    fn fromChar(c: u8) Space {
        return switch (c) {
            '.' => Space.Empty,
            '#' => Space.Tree,
            else => @panic("Invalid character"),
        };
    }
};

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

    const input = @embedFile("input.txt");
    var lineIter = std.mem.tokenizeScalar(u8, input, '\n');

    var map = std.ArrayList(std.ArrayList(Space)).empty;
    defer map.deinit(allocator.*);

    // Input reading
    while (lineIter.next()) |line| {
        var row = std.ArrayList(Space).empty;
        for (line) |c| {
            try row.append(allocator.*, Space.fromChar(c));
        }
        try map.append(allocator.*, row);
    }

    const width = map.items[0].items.len;
    const height = map.items.len;

    // Square counting

    var num_squares: u32 = 0;
    var num_rotated_squares: u32 = 0;
    for (0..height) |y| {
        for (0..width) |x| {
            const space = map.items[y].items[x];
            if (space != Space.Tree) {
                continue;
            }

            for (1..(width - x)) |i| {
                if (y + i >= height) {
                    break;
                }

                // Check for 'normal' square
                // zig fmt: off
                if (
                    map.items[y].items[x + i] == Space.Tree
                    and map.items[y + i].items[x] == Space.Tree
                    and map.items[y + i].items[x + i] == Space.Tree
                ) {
                    num_squares += 1;
                }
                // zig fmt: on

                // Go over possible rotations
                for (1..(height - y)) |j| {
                    if (j > x or y + i + j >= height) {
                        break;
                    }

                    // zig fmt: off
                    if (
                        map.items[y + j].items[x + i] == Space.Tree
                        and map.items[y + i + j].items[x + i - j] == Space.Tree
                        and map.items[y + i].items[x - j] == Space.Tree
                    ) {
                        num_rotated_squares += 1;
                    }
                    // zig fmt: on
                }
            }
        }
    }

    try stdout.print("[Part 1] Number of squares: {:>4}\n", .{num_squares});
    try stdout.print("[Part 2] Number of squares: {:>4}\n", .{num_squares + num_rotated_squares});
}
