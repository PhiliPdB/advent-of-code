const std = @import("std");

const Range = @import("range.zig").Range;

pub const Instruction = struct {
    sign: i64,
    value: i64,

    condition_greater: bool,
    condition_less: bool,
    condition_value: ?i64,

    pub fn fromString(s: []const u8) !@This() {
        var sign: i64 = undefined;
        var value: i64 = undefined;

        const condition_break = std.mem.find(u8, s, "if") orelse s.len + 1;

        const instruction_part = s[6 .. condition_break - 1];
        // Can be "acc + X" or "X - acc"
        if (std.mem.startsWith(u8, instruction_part, "acc + ")) {
            sign = 1;
            const value_str = instruction_part[6..];
            value = try std.fmt.parseInt(i64, value_str, 10);
        } else {
            sign = -1;
            var parts = std.mem.tokenizeScalar(u8, instruction_part, ' ');
            const value_str = parts.next() orelse "";
            value = try std.fmt.parseInt(i64, value_str, 10);
        }

        if (condition_break < s.len) {
            const condition_part = s[condition_break + 3 ..];
            const condition_value = try std.fmt.parseInt(i64, condition_part[6..], 10);

            const condition_greater = std.mem.startsWith(u8, condition_part, "acc > ");
            const condition_less = std.mem.startsWith(u8, condition_part, "acc < ");

            return @This(){
                .sign = sign,
                .value = value,

                .condition_greater = condition_greater,
                .condition_less = condition_less,
                .condition_value = condition_value,
            };
        } else {
            return @This(){
                .sign = sign,
                .value = value,

                .condition_greater = false,
                .condition_less = false,
                .condition_value = null,
            };
        }
    }

    pub fn print(self: *const @This(), writer: *std.Io.Writer) !void {
        try writer.print("acc = ", .{});
        if (self.sign == 1) {
            try writer.print("acc + {d}", .{self.value});
        } else {
            try writer.print("{d} - acc", .{self.value});
        }
        if (self.condition_value) |cond_val| {
            if (self.condition_greater) {
                try writer.print(" if acc > {d}", .{cond_val});
            } else if (self.condition_less) {
                try writer.print(" if acc < {d}", .{cond_val});
            }
        }
        try writer.print("\n", .{});
    }

    pub fn eval(self: *const @This(), acc: i64) i64 {
        if (self.condition_value) |cond_val| {
            if (self.condition_greater and acc <= cond_val) {
                return acc;
            } else if (self.condition_less and acc >= cond_val) {
                return acc;
            }
        }

        return acc * self.sign + self.value;
    }

    pub fn backwardEval(self: *const @This(), allocator: std.mem.Allocator, acc: Range) !std.ArrayList(Range) {
        var list = std.ArrayList(Range).empty;
        try list.ensureTotalCapacity(allocator, 2);

        var prev_range = Range{
            .start = self.prevValue(acc.start),
            .end = self.prevValue(acc.end),
        };
        if (self.sign == -1) {
            std.mem.swap(i64, &prev_range.start, &prev_range.end);
        }
        std.debug.assert(prev_range.valid());

        if (self.condition_value) |cond_val| {
            if (self.condition_greater) {
                const greater_range = prev_range.greater(cond_val);
                const less_range = acc.less(cond_val + 1);

                // Items that are <= cond_val don't have the instruction applied
                if (less_range.valid()) {
                    try list.append(allocator, less_range);
                }

                if (greater_range.valid()) {
                    try list.append(allocator, greater_range);
                }
            } else if (self.condition_less) {
                const less_range = prev_range.less(cond_val);
                const greater_range = acc.greater(cond_val - 1);

                if (greater_range.valid()) {
                    try list.append(allocator, greater_range);
                }

                if (less_range.valid()) {
                    try list.append(allocator, less_range);
                }
            }
        } else {
            try list.append(allocator, prev_range);
        }

        return list;
    }

    fn prevValue(self: *const @This(), acc: i64) i64 {
        return (acc - self.value) * self.sign;
    }
};
