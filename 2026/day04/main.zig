const std = @import("std");

const Color = enum {
    Red,
    Orange,
    Yellow,
    Green,
    Blue,
    Violet,
    Any,

    fn fromChar(c: u8) @This() {
        return switch (c) {
            'r' => .Red,
            'o' => .Orange,
            'y' => .Yellow,
            'g' => .Green,
            'b' => .Blue,
            'v' => .Violet,
            '?' => .Any,
            else => @panic("Invalid color character"),
        };
    }
};

fn repeats(barcode: []const Color, len: usize) bool {
    for (0..len) |i| {
        var color: Color = .Any;

        var j = i;
        while (j < barcode.len) : (j += len) {
            if (barcode[j] == .Any) {
                continue;
            }

            if (color == .Any) {
                color = barcode[j];
            } else if (color != barcode[j]) {
                return false;
            }
        }
    }

    return true;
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
    var lineIterator = std.mem.tokenizeScalar(u8, input, '\n');

    var barcodes = std.ArrayList([]Color).empty;
    defer barcodes.deinit(allocator.*);

    var giant_barcode = try allocator.alloc(Color, input.len);
    defer allocator.free(giant_barcode);
    var giant_barcode_len: usize = 0;

    while (lineIterator.next()) |line| {
        var barcode = try allocator.alloc(Color, line.len);

        for (0.., line) |i, c| {
            const color = Color.fromChar(c);
            barcode[i] = color;

            giant_barcode[giant_barcode_len] = color;
            giant_barcode_len += 1;
        }

        try barcodes.append(allocator.*, barcode);
    }
    // Trim space reserved for newlines
    giant_barcode = giant_barcode[0..giant_barcode_len];

    var required_instructions: usize = 0;
    for (barcodes.items) |barcode| {
        for (1..barcode.len + 1) |len| {
            if (repeats(barcode, len)) {
                required_instructions += len;
                break;
            }
        }
    }
    try stdout.print("[Part 1] Required instructions: {}\n", .{required_instructions});

    for (1..giant_barcode.len + 1) |len| {
        if (repeats(giant_barcode, len)) {
            try stdout.print("[Part 2] Required instructions: {}\n", .{len});
            break;
        }
    }
}
