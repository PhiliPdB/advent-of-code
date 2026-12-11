const std = @import("std");

pub const Range = struct {
    start: i64,
    end: i64,

    pub fn len(self: *const @This()) i64 {
        return self.end - self.start + 1;
    }

    pub fn valid(self: *const @This()) bool {
        return self.start <= self.end;
    }

    pub fn greater(self: *const @This(), threshold: i64) @This() {
        return @This(){
            .start = @max(self.start, threshold + 1),
            .end = self.end,
        };
    }

    pub fn less(self: *const @This(), threshold: i64) @This() {
        return @This(){
            .start = self.start,
            .end = @min(self.end, threshold - 1),
        };
    }

    pub fn lessThan(_: void, a: @This(), b: @This()) bool {
        return a.start < b.start;
    }

    pub fn format(self: @This(), writer: *std.Io.Writer) !void {
        return writer.print("[{d}, {d}]", .{ self.start, self.end });
    }
};
