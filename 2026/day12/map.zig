const std = @import("std");

const Direction = enum {
    Up,
    Down,
    Left,
    Right,

    pub fn indexNumber(self: @This(), to: @This()) usize {
        return switch (self) {
            .Up => switch (to) {
                .Up => @panic("Invalid direction transition"),
                .Down => 5,
                .Left => 1,
                .Right => 3,
            },
            .Down => switch (to) {
                .Up => 5,
                .Down => @panic("Invalid direction transition"),
                .Left => 2,
                .Right => 4,
            },
            .Left => switch (to) {
                .Up => 1,
                .Down => 2,
                .Left => @panic("Invalid direction transition"),
                .Right => 0,
            },
            .Right => switch (to) {
                .Up => 3,
                .Down => 4,
                .Left => 0,
                .Right => @panic("Invalid direction transition"),
            },
        };
    }
};

const PrioQueueItem = struct {
    from: Direction,
    x: usize,
    y: usize,
    distance: u64,

    pub fn order(_: void, a: @This(), b: @This()) std.math.Order {
        return std.math.order(a.distance, b.distance);
    }
};

pub const Map = struct {
    size: usize,
    recursive: []const u8,
    mundane: []const bool,

    pub fn shortestMundanePaths(self: *const @This(), allocator: std.mem.Allocator) ![6]?u64 {
        return .{
            // 0: Left right
            try self.shortestMundanePath(allocator, .Left, .Right),
            // 1: left up
            try self.shortestMundanePath(allocator, .Left, .Up),
            // 2: left down
            try self.shortestMundanePath(allocator, .Left, .Down),
            // 3: right up
            try self.shortestMundanePath(allocator, .Right, .Up),
            // 4: right down
            try self.shortestMundanePath(allocator, .Right, .Down),
            // 5: up down
            try self.shortestMundanePath(allocator, .Up, .Down),
        };
    }

    fn shortestMundanePath(
        self: *const @This(),
        allocator: std.mem.Allocator,
        from: Direction,
        to: Direction,
    ) !?u64 {
        var queue = std.Deque(struct {
            x: usize,
            y: usize,
            steps: u64,
        }).empty;
        defer queue.deinit(allocator);

        var visited = std.AutoHashMap(struct { x: usize, y: usize }, void).init(allocator);
        defer visited.deinit();

        try queue.pushBack(allocator, .{
            .x = self.getX(from),
            .y = self.getY(from),
            .steps = 1,
        });
        while (queue.popFront()) |current| {
            std.debug.assert(self.mundane[current.y * self.size + current.x]);

            if (current.x == self.getX(to) and current.y == self.getY(to)) {
                return current.steps;
            }

            if (visited.contains(.{ .x = current.x, .y = current.y })) {
                continue;
            }
            try visited.put(.{ .x = current.x, .y = current.y }, {});

            // Up
            if (current.y > 0 and self.mundane[(current.y - 1) * self.size + current.x]) {
                try queue.pushBack(allocator, .{ .x = current.x, .y = current.y - 1, .steps = current.steps + 1 });
            }
            // Down
            if (current.y < self.size - 1 and self.mundane[(current.y + 1) * self.size + current.x]) {
                try queue.pushBack(allocator, .{ .x = current.x, .y = current.y + 1, .steps = current.steps + 1 });
            }
            // Left
            if (current.x > 0 and self.mundane[current.y * self.size + current.x - 1]) {
                try queue.pushBack(allocator, .{ .x = current.x - 1, .y = current.y, .steps = current.steps + 1 });
            }
            // Right
            if (current.x < self.size - 1 and self.mundane[current.y * self.size + current.x + 1]) {
                try queue.pushBack(allocator, .{ .x = current.x + 1, .y = current.y, .steps = current.steps + 1 });
            }
        }

        return null;
    }

    pub fn shortestRecursivePaths(
        self: *const @This(),
        allocator: std.mem.Allocator,
        distances: *const std.array_hash_map.Auto(u8, [6]?u64),
    ) ![6]?u64 {
        return .{
            // 0: Left right
            try self.shortestRecursivePath(allocator, distances, .Left, .Right),
            // 1: left up
            try self.shortestRecursivePath(allocator, distances, .Left, .Up),
            // 2: left down
            try self.shortestRecursivePath(allocator, distances, .Left, .Down),
            // 3: right up
            try self.shortestRecursivePath(allocator, distances, .Right, .Up),
            // 4: right down
            try self.shortestRecursivePath(allocator, distances, .Right, .Down),
            // 5: up down
            try self.shortestRecursivePath(allocator, distances, .Up, .Down),
        };
    }

    fn shortestRecursivePath(
        self: *const @This(),
        allocator: std.mem.Allocator,
        distances: *const std.array_hash_map.Auto(u8, [6]?u64),
        from: Direction,
        to: Direction,
    ) !?u64 {
        var queue = std.PriorityQueue(PrioQueueItem, void, PrioQueueItem.order).empty;
        defer queue.deinit(allocator);

        var visited = std.AutoHashMap(struct {
            x: usize,
            y: usize,
            from: Direction,
        }, void).init(allocator);
        defer visited.deinit();

        try queue.push(allocator, .{
            .from = from,
            .x = self.getX(from),
            .y = self.getY(from),
            .distance = 0,
        });
        while (queue.pop()) |current| {
            if (current.x == self.getX(to) and current.y == self.getY(to)) {
                const current_room = self.recursive[current.y * self.size + current.x];
                const ds = distances.get(current_room).?;
                const rem_distance = ds[current.from.indexNumber(to)] orelse return null;

                return current.distance + rem_distance;
            }

            if (visited.contains(.{ .x = current.x, .y = current.y, .from = current.from })) {
                continue;
            }
            try visited.put(.{ .x = current.x, .y = current.y, .from = current.from }, {});

            const current_room = self.recursive[current.y * self.size + current.x];
            const ds = distances.get(current_room).?;

            // Up
            if (current.y > 0 and current.from != .Up and ds[current.from.indexNumber(.Up)] != null) {
                try queue.push(allocator, .{
                    .from = .Down,
                    .x = current.x,
                    .y = current.y - 1,
                    .distance = current.distance + ds[current.from.indexNumber(.Up)].?,
                });
            }
            // Down
            if (current.y < self.size - 1 and current.from != .Down and ds[current.from.indexNumber(.Down)] != null) {
                try queue.push(allocator, .{
                    .from = .Up,
                    .x = current.x,
                    .y = current.y + 1,
                    .distance = current.distance + ds[current.from.indexNumber(.Down)].?,
                });
            }
            // Left
            if (current.x > 0 and current.from != .Left and ds[current.from.indexNumber(.Left)] != null) {
                try queue.push(allocator, .{
                    .from = .Right,
                    .x = current.x - 1,
                    .y = current.y,
                    .distance = current.distance + ds[current.from.indexNumber(.Left)].?,
                });
            }
            // Right
            if (current.x < self.size - 1 and current.from != .Right and ds[current.from.indexNumber(.Right)] != null) {
                try queue.push(allocator, .{
                    .from = .Left,
                    .x = current.x + 1,
                    .y = current.y,
                    .distance = current.distance + ds[current.from.indexNumber(.Right)].?,
                });
            }
        }

        return null;
    }

    pub fn fromString(allocator: std.mem.Allocator, s: []const u8) !@This() {
        const break_pos = std.mem.find(u8, s, "\n\n") orelse return error.InvalidInput;
        const recursive_str = s[0..break_pos];
        const mundane_str = s[break_pos + 2 ..];

        var recursive_line_iter = std.mem.tokenizeScalar(u8, recursive_str, '\n');
        const size = recursive_line_iter.next().?.len;
        recursive_line_iter.reset();

        var recursive = try allocator.alloc(u8, size * size);
        var mundane = try allocator.alloc(bool, size * size);

        var i: usize = 0;
        while (recursive_line_iter.next()) |line| {
            for (line) |c| {
                recursive[i] = c;
                i += 1;
            }
        }

        var mundane_line_iter = std.mem.tokenizeScalar(u8, mundane_str, '\n');
        i = 0;
        while (mundane_line_iter.next()) |line| {
            for (line) |c| {
                mundane[i] = c == '.';
                i += 1;
            }
        }

        return @This(){
            .size = size,
            .recursive = recursive,
            .mundane = mundane,
        };
    }

    fn getX(self: *const @This(), dir: Direction) usize {
        return switch (dir) {
            .Up, .Down => self.size / 2,
            .Left => 0,
            .Right => self.size - 1,
        };
    }

    fn getY(self: *const @This(), dir: Direction) usize {
        return switch (dir) {
            .Left, .Right => self.size / 2,
            .Up => 0,
            .Down => self.size - 1,
        };
    }
};
