const std = @import("std");

pub const DisjointSet = struct {
    roots: []usize,
    sizes: []usize,
    groups: usize,
    allocator: std.mem.Allocator,

    pub fn init(allocator: std.mem.Allocator, n: usize) std.mem.Allocator.Error!@This() {
        var ret = @This(){
            .roots = try allocator.alloc(usize, n),
            .sizes = try allocator.alloc(usize, n),
            .groups = n,
            .allocator = allocator,
        };
        for (0..n) |i| {
            ret.roots[i] = i;
            ret.sizes[i] = 1;
        }
        return ret;
    }

    pub fn deinit(self: *@This()) void {
        self.allocator.free(self.roots);
        self.allocator.free(self.sizes);
    }

    pub fn find(self: *@This(), index: usize) usize {
        if (self.roots[index] == index) {
            return index;
        } else {
            self.roots[index] = self.find(self.roots[index]);
            return self.roots[index];
        }
    }

    pub fn merge(self: *@This(), u: usize, v: usize) bool {
        var ru = self.find(u);
        var rv = self.find(v);
        if (ru == rv) {
            return false;
        }
        if (self.sizes[ru] < self.sizes[rv]) {
            const tmp = ru;
            ru = rv;
            rv = tmp;
        }
        self.roots[rv] = ru;
        self.sizes[ru] += self.sizes[rv];
        self.groups -= 1;
        return true;
    }

    pub fn isSameSet(self: *@This(), u: usize, v: usize) bool {
        return self.find(u) == self.find(v);
    }

    pub fn len(self: @This()) usize {
        return self.roots.len;
    }
};
