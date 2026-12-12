const std = @import("std");

const Map = @import("map.zig").Map;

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

    var maps = std.array_hash_map.Auto(u8, Map).empty;
    defer maps.deinit(allocator.*);

    const input = @embedFile("input.txt");
    var input_iter = std.mem.tokenizeSequence(u8, input, "Room \"");

    while (input_iter.next()) |room| {
        const room_name = room[0];
        const map_str = std.mem.trim(u8, room[4..], "\n");
        const map = try Map.fromString(allocator.*, map_str);
        try maps.put(allocator.*, room_name, map);
    }

    var distances = std.array_hash_map.Auto(u8, [6]?u64).empty;
    defer distances.deinit(allocator.*);

    // Calculate mundane distances
    for (maps.keys(), maps.values()) |key, map| {
        const distance = try map.shortestMundanePaths(allocator.*);
        try distances.put(allocator.*, key, distance);
    }

    var new_distances = std.array_hash_map.Auto(u8, [6]?u64).empty;
    defer new_distances.deinit(allocator.*);

    // Recursively expand
    for (0..9) |_| {
        for (maps.keys(), maps.values()) |key, map| {
            const distance = try map.shortestRecursivePaths(allocator.*, &distances);
            try new_distances.put(allocator.*, key, distance);
        }

        std.mem.swap(std.array_hash_map.Auto(u8, [6]?u64), &distances, &new_distances);
        new_distances.clearRetainingCapacity();
    }

    try stdout.print("[Part 1] Shortest path: {}\n", .{distances.get('T').?[0].? - 1});
}
