const std = @import("std");

const Coord = struct {
    x: i32,
    y: i32,
};

const Map = struct {
    ids: std.array_hash_map.Auto(u32, u32),
    adjacency_list: std.ArrayList(std.ArrayList(u32)),

    fn from_string(allocator: *const std.mem.Allocator, s: []const u8) !@This() {
        var map = @This(){
            .ids = std.array_hash_map.Auto(u32, u32).empty,
            .adjacency_list = std.ArrayList(std.ArrayList(u32)).empty,
        };

        var line_iter = std.mem.tokenizeScalar(u8, s, '\n');
        while (line_iter.next()) |line| {
            // Line format: "A-B,C,D"
            const wire_pos = std.mem.indexOf(u8, line, "-").?;

            const wire_from = try std.fmt.parseInt(u32, line[0..wire_pos], 10);
            var wire_from_id: u32 = undefined;
            if (map.ids.get(wire_from)) |existing_id| {
                wire_from_id = existing_id;
            } else {
                wire_from_id = @intCast(map.ids.entries.len);
                try map.ids.put(allocator.*, wire_from, wire_from_id);
                try map.adjacency_list.append(allocator.*, std.ArrayList(u32).empty);
            }

            var wire_to_iter = std.mem.tokenizeScalar(u8, line[wire_pos + 1 ..], ',');
            while (wire_to_iter.next()) |wire_to_str| {
                const wire_to = try std.fmt.parseInt(u32, wire_to_str, 10);
                var wire_to_id: u32 = undefined;
                if (map.ids.get(wire_to)) |existing_id| {
                    wire_to_id = existing_id;
                } else {
                    wire_to_id = @intCast(map.ids.entries.len);
                    try map.ids.put(allocator.*, wire_to, wire_to_id);
                    try map.adjacency_list.append(allocator.*, std.ArrayList(u32).empty);
                }

                // Add the connection in both directions
                try map.adjacency_list.items[wire_from_id].append(allocator.*, wire_to_id);
                try map.adjacency_list.items[wire_to_id].append(allocator.*, wire_from_id);
            }
        }

        return map;
    }

    fn deinit(self: *@This(), allocator: *const std.mem.Allocator) void {
        self.adjacency_list.deinit(allocator.*);
        self.ids.deinit(allocator.*);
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

    var map = try Map.from_string(allocator, @embedFile("input.txt"));
    defer map.deinit(allocator);

    const size: u32 = std.math.sqrt(map.ids.entries.len);

    // Find first corner
    var corner: u32 = undefined;
    for (map.ids.keys(), map.ids.values()) |id, index| {
        if (map.adjacency_list.items[index].items.len == 2) {
            corner = id;
            break;
        }
    }

    // Build a grid from the found corner

    var grid: [][]u32 = try allocator.alloc([]u32, size);
    for (grid) |*row| {
        row.* = try allocator.alloc(u32, size);
    }
    grid[0][0] = corner;

    // Save coordinates needed for part 2
    var coord_1: Coord = undefined;
    var coord_2: Coord = undefined;
    var coord_3: Coord = undefined;
    var coord_2026: Coord = undefined;

    for (0..size - 1) |y| {
        for (0..size) |x| {
            const current_id = grid[y][x];
            const current_index = map.ids.get(current_id).?;

            if (current_id == 1) {
                coord_1 = Coord{ .x = @intCast(x), .y = @intCast(y) };
            } else if (current_id == 2) {
                coord_2 = Coord{ .x = @intCast(x), .y = @intCast(y) };
            } else if (current_id == 3) {
                coord_3 = Coord{ .x = @intCast(x), .y = @intCast(y) };
            } else if (current_id == 2026) {
                coord_2026 = Coord{ .x = @intCast(x), .y = @intCast(y) };
            }

            const neighbours = map.adjacency_list.items[current_index].items;

            // For row 0
            var fewest_neighbour: u32 = 4;
            var fewest_neighbour_id: ?u32 = null;
            var other_neighbour_id: ?u32 = null;

            for (neighbours) |neighbour_index| {
                const neighbour_id = map.ids.keys()[neighbour_index];
                if (y > 0 and grid[y - 1][x] == neighbour_id) {
                    // Already filled above
                    continue;
                }
                if (x > 0 and grid[y][x - 1] == neighbour_id) {
                    // Already filled left
                    continue;
                }
                if (y > 0 and x + 1 < size and grid[y][x + 1] == neighbour_id) {
                    // Already filled right
                    continue;
                }

                // Different logic in first row
                if (y == 0) {
                    const neighbour_count: u32 = @intCast(map.adjacency_list.items[neighbour_index].items.len);
                    if (fewest_neighbour_id == null) {
                        fewest_neighbour = neighbour_count;
                        fewest_neighbour_id = neighbour_id;
                    } else if (neighbour_count < fewest_neighbour) {
                        other_neighbour_id = fewest_neighbour_id;
                        fewest_neighbour = neighbour_count;
                        fewest_neighbour_id = neighbour_id;
                    } else {
                        other_neighbour_id = neighbour_id;
                    }
                    continue;
                }

                // Only one neighbour can be filled in in the row below (the rest is already filled in)
                grid[y + 1][x] = neighbour_id;
            }

            if (y == 0) {
                if (x + 1 < size) {
                    grid[y][x + 1] = fewest_neighbour_id.?;
                    grid[y + 1][x] = other_neighbour_id.?;
                } else {
                    grid[y + 1][x] = fewest_neighbour_id.?;
                }
            }
        }
    }

    try stdout.print("[Part 1] Middle light: {}\n", .{grid[size / 2][size / 2]});

    // Try all rotations and flips for find the correct orientation of the grid
    const goal_1 = Coord{ .x = 47, .y = 30 };
    const goal_2 = Coord{ .x = 29, .y = 59 };
    const goal_3 = Coord{ .x = 56, .y = 35 };

    find_coords: for (0..4) |_| {
        for (0..2) |_| {
            const x_offset = goal_1.x - coord_1.x;
            const y_offset = goal_1.y - coord_1.y;

            if (coord_2.x + x_offset == goal_2.x and coord_2.y + y_offset == goal_2.y and
                coord_3.x + x_offset == goal_3.x and coord_3.y + y_offset == goal_3.y)
            {
                try stdout.print("[Part 2] Coordinates of light 2026: {},{}\n", .{ coord_2026.x + x_offset, coord_2026.y + y_offset });
                break :find_coords;
            }

            // Flip all coordinates
            coord_1 = Coord{ .x = coord_1.y, .y = coord_1.x };
            coord_2 = Coord{ .x = coord_2.y, .y = coord_2.x };
            coord_3 = Coord{ .x = coord_3.y, .y = coord_3.x };
            coord_2026 = Coord{ .x = coord_2026.y, .y = coord_2026.x };
        }

        // Rotate all coordinates
        const grid_offset: i32 = @intCast(size / 2);
        coord_1 = Coord{ .x = coord_1.y, .y = -(coord_1.x - grid_offset) + grid_offset };
        coord_2 = Coord{ .x = coord_2.y, .y = -(coord_2.x - grid_offset) + grid_offset };
        coord_3 = Coord{ .x = coord_3.y, .y = -(coord_3.x - grid_offset) + grid_offset };
        coord_2026 = Coord{ .x = coord_2026.y, .y = -(coord_2026.x - grid_offset) + grid_offset };
    }
}
