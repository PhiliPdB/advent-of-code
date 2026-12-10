const std = @import("std");

fn Coord(T: type) type {
    return struct {
        x: T,
        y: T,
    };
}

const PrioQueueItem = struct {
    coord: []const Coord(u32),
    moves: u32,
    max_distance: u32,

    fn order(context: void, a: @This(), b: @This()) std.math.Order {
        _ = context;
        return std.math.order(a.moves + a.max_distance, b.moves + b.max_distance);
    }
};

pub const Region = struct {
    width: usize,
    height: usize,

    robots: []const Coord(u32),
    shelters: []const Coord(u32),
    is_path: []const bool,

    distance_cache: []?u32,

    pub fn fromString(allocator: std.mem.Allocator, s: []const u8) !@This() {
        var lines = std.mem.tokenizeScalar(u8, s, '\n');

        var width: usize = 0;
        var height: usize = 0;
        while (lines.next()) |line| : (height += 1) {
            width = line.len;
        }

        var robots = std.ArrayList(Coord(u32)).empty;
        var shelters = std.ArrayList(Coord(u32)).empty;

        var is_path = try allocator.alloc(bool, width * height);

        lines.reset();
        var y: usize = 0;
        while (lines.next()) |line| : (y += 1) {
            for (0.., line) |x, c| {
                const idx = y * width + x;
                is_path[idx] = c != '#';

                if (c == '@') {
                    try robots.append(allocator, .{ .x = @intCast(x), .y = @intCast(y) });
                } else if (c == 'S') {
                    try shelters.append(allocator, .{ .x = @intCast(x), .y = @intCast(y) });
                }
            }
        }

        const distance_cache = try allocator.alloc(?u32, width * height);
        for (distance_cache) |*d| {
            d.* = null;
        }

        return Region{
            .width = width,
            .height = height,
            .robots = try robots.toOwnedSlice(allocator),
            .shelters = try shelters.toOwnedSlice(allocator),
            .is_path = is_path,
            .distance_cache = distance_cache,
        };
    }

    pub fn totalShortestPath(self: *@This(), allocator: std.mem.Allocator) !u32 {
        var total: u32 = 0;
        for (0..self.robots.len) |i| {
            const distance = try self.shortestPath(allocator, i);
            total += distance;
        }
        return total;
    }

    pub fn shortestPath(self: *@This(), allocator: std.mem.Allocator, shelter_index: usize) !u32 {
        var queue = std.Deque(struct {
            coord: Coord(u32),
            distance: u32,
        }).empty;
        defer queue.deinit(allocator);

        var best_distance: u32 = undefined;

        try queue.pushBack(allocator, .{ .coord = self.shelters[shelter_index], .distance = 0 });
        while (queue.popFront()) |current| {
            // Check if visited
            const idx = current.coord.y * self.width + current.coord.x;
            if (self.distance_cache[idx] != null) {
                continue;
            }
            self.distance_cache[idx] = current.distance;

            if (self.isRobot(current.coord)) {
                best_distance = current.distance;
                // Continue searching, to fill in the complete distance cache (needed for broadcastShortestPath)
            }

            if (current.coord.y > 0) { // Up
                const up = Coord(u32){ .x = current.coord.x, .y = current.coord.y - 1 };
                if (self.is_path[up.y * self.width + up.x]) {
                    try queue.pushBack(allocator, .{ .coord = up, .distance = current.distance + 1 });
                }
            }
            if (current.coord.y < self.height - 1) { // Down
                const down = Coord(u32){ .x = current.coord.x, .y = current.coord.y + 1 };
                if (self.is_path[down.y * self.width + down.x]) {
                    try queue.pushBack(allocator, .{ .coord = down, .distance = current.distance + 1 });
                }
            }
            if (current.coord.x > 0) { // Left
                const left = Coord(u32){ .x = current.coord.x - 1, .y = current.coord.y };
                if (self.is_path[left.y * self.width + left.x]) {
                    try queue.pushBack(allocator, .{ .coord = left, .distance = current.distance + 1 });
                }
            }
            if (current.coord.x < self.width - 1) { // Right
                const right = Coord(u32){ .x = current.coord.x + 1, .y = current.coord.y };
                if (self.is_path[right.y * self.width + right.x]) {
                    try queue.pushBack(allocator, .{ .coord = right, .distance = current.distance + 1 });
                }
            }
        }

        return best_distance;
    }

    pub fn broadcastShortestPath(self: *const @This(), allocator: std.mem.Allocator) !u32 {
        var visited = std.AutoHashMap(Coord(u64), void).init(allocator);
        defer visited.deinit();

        var queue = std.PriorityQueue(
            PrioQueueItem,
            void,
            PrioQueueItem.order,
        ).empty;
        defer queue.deinit(allocator);

        var initial_coords = try allocator.alloc(Coord(u32), self.robots.len);
        var max_distance: u32 = 0;
        for (0..self.robots.len) |i| {
            initial_coords[i] = self.robots[i];

            const distance = self.distance_cache[self.robots[i].y * self.width + self.robots[i].x] orelse unreachable;
            if (distance > max_distance) {
                max_distance = distance;
            }
        }
        try queue.push(allocator, .{
            .coord = initial_coords,
            .moves = 0,
            .max_distance = max_distance,
        });

        while (queue.pop()) |current| {
            defer allocator.free(current.coord);

            if (current.max_distance == 0) {
                // All robots are at shelters
                return current.moves;
            }

            // Hacky hash function for visited set
            var coord_sum = Coord(u64){ .x = 0, .y = 0 };
            const factor: u64 = 400 / self.robots.len;
            var current_factor: u64 = 1;
            for (0..current.coord.len) |i| {
                coord_sum.x += current_factor * current.coord[i].x;
                coord_sum.y += current_factor * current.coord[i].y;
                current_factor *= factor;
            }
            if (visited.contains(coord_sum)) {
                continue;
            }
            try visited.put(coord_sum, {});

            // Move up
            var up_coords = try allocator.alloc(Coord(u32), current.coord.len);
            var up_max_distance: u32 = 0;
            for (0..current.coord.len) |i| {
                const coord = current.coord[i];
                if (coord.y > 0 and self.is_path[(coord.y - 1) * self.width + coord.x]) {
                    up_coords[i] = Coord(u32){ .x = coord.x, .y = coord.y - 1 };
                } else {
                    up_coords[i] = coord;
                }

                const distance = self.distance_cache[up_coords[i].y * self.width + up_coords[i].x] orelse unreachable;
                if (distance > up_max_distance) {
                    up_max_distance = distance;
                }
            }
            try queue.push(allocator, .{
                .coord = up_coords,
                .moves = current.moves + 1,
                .max_distance = up_max_distance,
            });

            // Move down
            var down_coords = try allocator.alloc(Coord(u32), current.coord.len);
            var down_max_distance: u32 = 0;
            for (0..current.coord.len) |i| {
                const coord = current.coord[i];
                if (coord.y < self.height - 1 and self.is_path[(coord.y + 1) * self.width + coord.x]) {
                    down_coords[i] = Coord(u32){ .x = coord.x, .y = coord.y + 1 };
                } else {
                    down_coords[i] = coord;
                }

                const distance = self.distance_cache[down_coords[i].y * self.width + down_coords[i].x] orelse unreachable;
                if (distance > down_max_distance) {
                    down_max_distance = distance;
                }
            }
            try queue.push(allocator, .{
                .coord = down_coords,
                .moves = current.moves + 1,
                .max_distance = down_max_distance,
            });

            // Move left
            var left_coords = try allocator.alloc(Coord(u32), current.coord.len);
            var left_max_distance: u32 = 0;
            for (0..current.coord.len) |i| {
                const coord = current.coord[i];
                if (coord.x > 0 and self.is_path[coord.y * self.width + (coord.x - 1)]) {
                    left_coords[i] = Coord(u32){ .x = coord.x - 1, .y = coord.y };
                } else {
                    left_coords[i] = coord;
                }

                const distance = self.distance_cache[left_coords[i].y * self.width + left_coords[i].x] orelse unreachable;
                if (distance > left_max_distance) {
                    left_max_distance = distance;
                }
            }
            try queue.push(allocator, .{
                .coord = left_coords,
                .moves = current.moves + 1,
                .max_distance = left_max_distance,
            });

            // Move right
            var right_coords = try allocator.alloc(Coord(u32), current.coord.len);
            var right_max_distance: u32 = 0;
            for (0..current.coord.len) |i| {
                const coord = current.coord[i];
                if (coord.x < self.width - 1 and self.is_path[coord.y * self.width + (coord.x + 1)]) {
                    right_coords[i] = Coord(u32){ .x = coord.x + 1, .y = coord.y };
                } else {
                    right_coords[i] = coord;
                }

                const distance = self.distance_cache[right_coords[i].y * self.width + right_coords[i].x] orelse unreachable;
                if (distance > right_max_distance) {
                    right_max_distance = distance;
                }
            }
            try queue.push(allocator, .{
                .coord = right_coords,
                .moves = current.moves + 1,
                .max_distance = right_max_distance,
            });
        }

        unreachable;
    }

    fn isRobot(self: *const @This(), coord: Coord(u32)) bool {
        for (self.robots) |robot| {
            if (robot.x == coord.x and robot.y == coord.y) {
                return true;
            }
        }
        return false;
    }

    fn isShelter(self: *const @This(), coord: Coord(u32)) bool {
        for (self.shelters) |shelter| {
            if (shelter.x == coord.x and shelter.y == coord.y) {
                return true;
            }
        }
        return false;
    }
};
