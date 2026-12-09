const std = @import("std");

const DisjointSet = @import("disjoint_set.zig").DisjointSet;
const Map = @import("map.zig").Map;
const Tile = @import("tile.zig").Tile;

fn fillMap(map: *Map, block_same_loop: bool) void {
    while (true) {
        var has_changed = false;

        for (0..map.height) |y| {
            for (0..map.width) |x| {
                const tile = map.get(x, y);
                if (tile != .Any) {
                    continue;
                }

                // Check if this tile has connections to any of its neighbours
                // zig fmt: off
                const top_connection = y != 0 and (
                    map.get(x, y - 1) == .Vertical or
                    map.get(x, y - 1) == .DownRight or
                    map.get(x, y - 1) == .DownLeft
                );
                const bottom_connection = y != map.height - 1 and (
                    map.get(x, y + 1) == .Vertical or
                    map.get(x, y + 1) == .UpRight or
                    map.get(x, y + 1) == .UpLeft
                );
                const left_connection = x != 0 and (
                    map.get(x - 1, y) == .Horizontal or
                    map.get(x - 1, y) == .DownRight or
                    map.get(x - 1, y) == .UpRight
                );
                const right_connection = x != map.width - 1 and (
                    map.get(x + 1, y) == .Horizontal or
                    map.get(x + 1, y) == .DownLeft or
                    map.get(x + 1, y) == .UpLeft
                );
                // zig fmt: on

                const top_connection_int: u8 = @intCast(@intFromBool(top_connection));
                const bottom_connection_int: u8 = @intCast(@intFromBool(bottom_connection));
                const left_connection_int: u8 = @intCast(@intFromBool(left_connection));
                const right_connection_int: u8 = @intCast(@intFromBool(right_connection));

                // Check open neighbours where we potentially could connect to
                var top_open = y != 0 and map.get(x, y - 1) == .Any;
                var bottom_open = y != map.height - 1 and map.get(x, y + 1) == .Any;
                var left_open = x != 0 and map.get(x - 1, y) == .Any;
                var right_open = x != map.width - 1 and map.get(x + 1, y) == .Any;

                if (block_same_loop and map.num_loops() > 1) {
                    // Cannot connect to a neighbour in the same set, as this would create
                    // more than one loop in the map.
                    top_open = top_open and !map.isSameLoop(x, y, x, y - 1);
                    bottom_open = bottom_open and !map.isSameLoop(x, y, x, y + 1);
                    left_open = left_open and !map.isSameLoop(x, y, x - 1, y);
                    right_open = right_open and !map.isSameLoop(x, y, x + 1, y);
                }

                const top_open_int: u8 = @intCast(@intFromBool(top_open));
                const bottom_open_int: u8 = @intCast(@intFromBool(bottom_open));
                const left_open_int: u8 = @intCast(@intFromBool(left_open));
                const right_open_int: u8 = @intCast(@intFromBool(right_open));

                // Count the number of connections and open neighbours
                const connections: u8 = top_connection_int + bottom_connection_int + left_connection_int + right_connection_int;
                const open: u8 = top_open_int + bottom_open_int + left_open_int + right_open_int;

                if (connections == 2) {
                    // Two connections, so forced to connect to those neighbours.
                    // NOTE: With two connections the empty space is already in the same loop
                    //       as the two neigbhours we connect to.
                    if (top_connection and bottom_connection) {
                        map.set(x, y, .Vertical, false);
                    } else if (left_connection and right_connection) {
                        map.set(x, y, .Horizontal, false);
                    } else if (bottom_connection and right_connection) {
                        map.set(x, y, .DownRight, false);
                    } else if (bottom_connection and left_connection) {
                        map.set(x, y, .DownLeft, false);
                    } else if (top_connection and right_connection) {
                        map.set(x, y, .UpRight, false);
                    } else if (top_connection and left_connection) {
                        map.set(x, y, .UpLeft, false);
                    } else {
                        unreachable;
                    }
                    has_changed = true;
                } else if (connections + open == 2) {
                    // Only one possible way to connect to the neighbours
                    if ((top_connection or top_open) and (bottom_connection or bottom_open)) {
                        map.set(x, y, .Vertical, true);
                    } else if ((left_connection or left_open) and (right_connection or right_open)) {
                        map.set(x, y, .Horizontal, true);
                    } else if ((bottom_connection or bottom_open) and (right_connection or right_open)) {
                        map.set(x, y, .DownRight, true);
                    } else if ((bottom_connection or bottom_open) and (left_connection or left_open)) {
                        map.set(x, y, .DownLeft, true);
                    } else if ((top_connection or top_open) and (right_connection or right_open)) {
                        map.set(x, y, .UpRight, true);
                    } else if ((top_connection or top_open) and (left_connection or left_open)) {
                        map.set(x, y, .UpLeft, true);
                    } else {
                        unreachable;
                    }
                    has_changed = true;
                }
            }
        }

        if (!has_changed) {
            break;
        }
    }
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

    var map = try Map.fromString(allocator.*, @embedFile("input.txt"));
    defer map.deinit(allocator.*);

    // Part 1 fill in the map as much as possible
    fillMap(&map, false);
    try stdout.print("[Part 1] Printing cost: {}\n", .{map.printCost()});

    // Part 2 also block creating loops, so we can fill in more
    fillMap(&map, true);
    // Apparently this doesn't fill everything...
    fillMap(&map, false);
    try stdout.print("[Part 2] Printing cost: {}\n", .{map.printCost()});

    // Debugging: print the map
    // try stdout.print("\nFinal map:\n", .{});
    // for (0..map.height) |y| {
    //     for (0..map.width) |x| {
    //         try stdout.print("{c}", .{map.get(x, y).toChar()});
    //     }
    //     try stdout.print("\n", .{});
    // }
}
