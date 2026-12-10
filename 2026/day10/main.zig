const std = @import("std");

const Region = @import("region.zig").Region;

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

    var regions = std.ArrayList(Region).empty;
    defer regions.deinit(allocator.*);

    const input = @embedFile("input.txt");
    var region_iter = std.mem.tokenizeSequence(u8, input, "\n\n");
    while (region_iter.next()) |region_str| {
        const region = try Region.fromString(allocator.*, region_str);
        try regions.append(allocator.*, region);
    }

    var part1_region_product: u64 = 1;
    var part2_region_product: u64 = 1;
    for (regions.items) |*region| {
        const total = try region.totalShortestPath(allocator.*);
        part1_region_product *= total;

        const broadcast = try region.broadcastShortestPath(allocator.*);
        part2_region_product *= broadcast;
    }

    try stdout.print("[Part 1] Product: {:>11}\n", .{part1_region_product});
    try stdout.print("[Part 2] Product: {:>11}\n", .{part2_region_product});
}
