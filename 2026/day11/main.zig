const std = @import("std");

const Instruction = @import("instruction.zig").Instruction;
const Range = @import("range.zig").Range;

fn lineCount(comptime text: []const u8) usize {
    @setEvalBranchQuota(100_000);
    var n = 0;
    var iter = std.mem.tokenizeScalar(u8, text, '\n');
    while (iter.next()) |_| {
        n += 1;
    }
    return n;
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

    const input = @embedFile("input.txt");
    var instructions: [lineCount(input)]Instruction = undefined;

    var line_iter = std.mem.tokenizeScalar(u8, input, '\n');
    var line_index: usize = 0;
    while (line_iter.next()) |line| : (line_index += 1) {
        instructions[line_index] = try Instruction.fromString(line);
    }

    // Part 1

    var part1_acc: i64 = 2026;
    inline for (instructions) |instruction| {
        part1_acc = instruction.eval(part1_acc);
    }
    try stdout.print("[Part 1] Location ID: {}\n", .{part1_acc});

    // Part 2

    var current_acc = std.ArrayList(Range).empty;
    defer current_acc.deinit(allocator.*);
    var next_accs = std.ArrayList(Range).empty;
    defer next_accs.deinit(allocator.*);

    try current_acc.append(allocator.*, .{ .start = 2026, .end = 2026 });

    var instruction_index: usize = instructions.len - 1;
    while (true) : (instruction_index -= 1) {
        const instruction = &instructions[instruction_index];
        next_accs.clearRetainingCapacity();

        for (current_acc.items) |acc| {
            var prev_accs = try instruction.backwardEval(allocator.*, acc);
            for (prev_accs.items) |prev_acc| {
                try next_accs.append(allocator.*, prev_acc);
            }
            prev_accs.deinit(allocator.*);
        }

        std.mem.swap(std.ArrayList(Range), &current_acc, &next_accs);

        // Try merge/reduce number of ranges
        std.mem.sortUnstable(Range, current_acc.items, {}, Range.lessThan);
        var i: usize = 1;
        while (i < current_acc.items.len) {
            // Check if i-1 and i overlap
            if (current_acc.items[i - 1].end + 1 >= current_acc.items[i].start) {
                // Merge them
                current_acc.items[i - 1].end = @max(current_acc.items[i - 1].end, current_acc.items[i].end);
                // Remove i
                _ = current_acc.orderedRemove(i);
            } else {
                i += 1;
            }
        }

        if (instruction_index == 0) {
            break;
        }
    }

    var total_ids: i64 = 0;
    for (current_acc.items) |acc| {
        total_ids += acc.len();
    }

    try stdout.print("[Part 2] Number of Location IDs: {}\n", .{total_ids});
}
