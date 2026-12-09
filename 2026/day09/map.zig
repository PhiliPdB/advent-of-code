const std = @import("std");

const DisjointSet = @import("disjoint_set.zig").DisjointSet;
const Tile = @import("tile.zig").Tile;

pub const Map = struct {
    width: usize,
    height: usize,
    tiles: []Tile,
    loop_sets: DisjointSet,

    pub fn fromString(allocator: std.mem.Allocator, s: []const u8) !@This() {
        var lines = std.mem.tokenizeScalar(u8, s, '\n');

        var height: usize = 0;
        var width: usize = 0;
        while (lines.next()) |line| : (height += 1) {
            width = line.len;
        }

        lines.reset();
        var tiles = try allocator.alloc(Tile, width * height);
        var i: usize = 0;
        while (lines.next()) |line| {
            for (line) |c| {
                tiles[i] = Tile.fromChar(c);
                i += 1;
            }
        }

        const loop_sets = try DisjointSet.init(allocator, width * height);

        var map = @This(){
            .width = width,
            .height = height,
            .tiles = tiles,
            .loop_sets = loop_sets,
        };

        for (0..height) |y| {
            for (0..width) |x| {
                map.connectTile(x, y);
            }
        }

        return map;
    }

    pub fn deinit(self: *@This(), allocator: std.mem.Allocator) void {
        allocator.free(self.tiles);
        self.loop_sets.deinit();
    }

    pub fn index(self: *const @This(), x: usize, y: usize) usize {
        return y * self.width + x;
    }

    pub fn get(self: *const @This(), x: usize, y: usize) Tile {
        return self.tiles[self.index(x, y)];
    }

    pub fn set(self: *@This(), x: usize, y: usize, tile: Tile, connect: bool) void {
        self.tiles[self.index(x, y)] = tile;

        if (connect) {
            self.connectTile(x, y);
        }
    }

    pub fn num_loops(self: *const @This()) usize {
        return self.loop_sets.groups;
    }

    pub fn isSameLoop(self: *@This(), x1: usize, y1: usize, x2: usize, y2: usize) bool {
        return self.loop_sets.isSameSet(self.index(x1, y1), self.index(x2, y2));
    }

    pub fn printCost(self: *const @This()) u64 {
        var total_cost: u64 = 0;
        for (0..self.height) |y| {
            for (0..self.width) |x| {
                const tile = self.get(x, y);
                const position_factor = 1 + y + 1000 * x;
                total_cost += tile.baseCost() * position_factor;
            }
        }
        return total_cost;
    }

    fn connectTile(self: *@This(), x: usize, y: usize) void {
        switch (self.get(x, y)) {
            .Vertical => {
                _ = self.loop_sets.merge(self.index(x, y), self.index(x, y - 1));
                _ = self.loop_sets.merge(self.index(x, y), self.index(x, y + 1));
            },
            .Horizontal => {
                _ = self.loop_sets.merge(self.index(x, y), self.index(x - 1, y));
                _ = self.loop_sets.merge(self.index(x, y), self.index(x + 1, y));
            },
            .DownRight => {
                _ = self.loop_sets.merge(self.index(x, y), self.index(x + 1, y));
                _ = self.loop_sets.merge(self.index(x, y), self.index(x, y + 1));
            },
            .DownLeft => {
                _ = self.loop_sets.merge(self.index(x, y), self.index(x - 1, y));
                _ = self.loop_sets.merge(self.index(x, y), self.index(x, y + 1));
            },
            .UpRight => {
                _ = self.loop_sets.merge(self.index(x, y), self.index(x + 1, y));
                _ = self.loop_sets.merge(self.index(x, y), self.index(x, y - 1));
            },
            .UpLeft => {
                _ = self.loop_sets.merge(self.index(x, y), self.index(x - 1, y));
                _ = self.loop_sets.merge(self.index(x, y), self.index(x, y - 1));
            },
            .Obstructed => {},
            .Any => {},
        }
    }
};
