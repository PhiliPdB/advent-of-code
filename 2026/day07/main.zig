const std = @import("std");

const Coord = struct {
    x: i32,
    y: i32,
};

const Instruction = union(enum) {
    location: Coord,
    offset: struct { from: []const u8, dx: i32, dy: i32 },
    between: struct { a: []const u8, b: []const u8 },

    fn fromString(s: []const u8) !struct { name: []const u8, instruction: Instruction } {
        if (std.mem.find(u8, s, " is at ")) |pos| {
            const name = s[0..pos];
            const coord_break = std.mem.find(u8, s[pos + 7 ..], ",").?;
            const x = try std.fmt.parseInt(i32, s[pos + 7 .. pos + 7 + coord_break], 10);
            const y = try std.fmt.parseInt(i32, s[pos + 7 + coord_break + 1 ..], 10);
            return .{
                .name = name,
                .instruction = @This(){ .location = .{ .x = x, .y = y } },
            };
        } else if (std.mem.find(u8, s, " is between ")) |pos| {
            const name = s[0..pos];
            const between_pos = pos + 12;
            const and_pos = std.mem.find(u8, s[between_pos..], " and ").?;
            const a = s[between_pos .. between_pos + and_pos];
            const b = s[between_pos + and_pos + 5 ..];
            return .{
                .name = name,
                .instruction = @This(){ .between = .{ .a = a, .b = b } },
            };
        } else if (std.mem.find(u8, s, " is ")) |pos| {
            const name = s[0..pos];
            const from_pos = std.mem.find(u8, s[pos + 4 ..], " from ").?;
            const from = s[pos + 4 + from_pos + 6 ..];

            const offset = s[pos + 4 .. pos + 4 + from_pos];
            const coord_break = std.mem.find(u8, offset, ",").?;
            const dx = try std.fmt.parseInt(i32, offset[0..coord_break], 10);
            const dy = try std.fmt.parseInt(i32, offset[coord_break + 1 ..], 10);
            return .{
                .name = name,
                .instruction = @This(){ .offset = .{ .from = from, .dx = dx, .dy = dy } },
            };
        }

        unreachable; // Invalid instruction format
    }
};

fn getCoordinate(location: []const u8, instructions: *std.StringHashMap(Instruction)) !Coord {
    switch (instructions.get(location).?) {
        .location => |loc| {
            return loc;
        },
        .offset => |off| {
            const from_coord = try getCoordinate(off.from, instructions);
            const new_coord: Coord = .{
                .x = from_coord.x + off.dx,
                .y = from_coord.y + off.dy,
            };
            try instructions.put(location, .{ .location = new_coord });
            return new_coord;
        },
        .between => |btw| {
            const a_coord = try getCoordinate(btw.a, instructions);
            const b_coord = try getCoordinate(btw.b, instructions);
            const mid_coord: Coord = .{
                .x = @divTrunc(a_coord.x + b_coord.x, 2),
                .y = @divTrunc(a_coord.y + b_coord.y, 2),
            };
            try instructions.put(location, .{ .location = mid_coord });
            return mid_coord;
        },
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

    var instructions = std.StringHashMap(Instruction).init(allocator.*);
    defer instructions.deinit();

    const input = @embedFile("input.txt");
    var line_iter = std.mem.tokenizeScalar(u8, input, '\n');
    while (line_iter.next()) |line| {
        const location_instruction = try Instruction.fromString(line);
        try instructions.put(location_instruction.name, location_instruction.instruction);
    }

    const shovel_coord = try getCoordinate("SHOVEL", &instructions);
    try stdout.print("[Part 1] SHOVEL is at: {},{}\n", .{ shovel_coord.x, shovel_coord.y });
}
