const std = @import("std");

const HashMap = std.array_hash_map.Auto(u32, u32);

const SortCtx = struct {
    map: *HashMap,

    pub fn lessThan(ctx: @This(), a_index: usize, b_index: usize) bool {
        const va = ctx.map.values()[a_index];
        const vb = ctx.map.values()[b_index];
        return va > vb; // frequency, descending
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
    var inputIter = std.mem.tokenizeScalar(u8, input, '\n');

    // Collect counts of each ID
    var counts: HashMap = .empty;
    defer counts.deinit(allocator.*);
    while (inputIter.next()) |line| {
        const id = try std.fmt.parseInt(u32, line, 10);

        if (counts.getEntry(id)) |entry| {
            entry.value_ptr.* += 1;
        } else {
            try counts.put(allocator.*, id, 1);
        }
    }
    // and sort
    counts.sortUnstable(SortCtx{ .map = &counts });

    // Answer printing

    const part1_answer = counts.keys()[0] * counts.keys()[1] * counts.keys()[2];
    try stdout.print("Part 1 answer: {d}\n", .{part1_answer});

    const part2_answer = counts.keys()[counts.count() - 1] * counts.keys()[counts.count() - 2] * counts.keys()[counts.count() - 3];
    try stdout.print("Part 2 answer: {d}\n", .{part2_answer});
}
