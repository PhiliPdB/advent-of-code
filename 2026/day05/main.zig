const std = @import("std");

const Button = union(enum) {
    number: u32,
    multiply: u32,
    divide: u32,
    replace: struct {
        old: u32,
        new: u32,
    },
    octal: void,
    backspace: void,

    fn fromString(s: []const u8) !@This() {
        const value = std.mem.trim(u8, s, "[]");
        if (value[0] == '*') {
            const num = try std.fmt.parseInt(u32, value[1..], 10);
            return @This(){ .multiply = num };
        } else if (value[0] == '/') {
            const num = try std.fmt.parseInt(u32, value[1..], 10);
            return @This(){ .divide = num };
        } else if (std.mem.eql(u8, value, "oct")) {
            return @This(){ .octal = {} };
        } else if (std.mem.eql(u8, value, "bksp")) {
            return @This(){ .backspace = {} };
        } else if (std.mem.find(u8, value, "->")) |pos| {
            const old = try std.fmt.parseInt(u32, value[0..pos], 10);
            const new = try std.fmt.parseInt(u32, value[pos + 2 ..], 10);
            return @This(){ .replace = .{ .old = old, .new = new } };
        } else {
            const num = try std.fmt.parseInt(u32, value, 10);
            return @This(){ .number = num };
        }
    }
};

fn button_value(value: u32, button: Button) !u32 {
    var new_value: u32 = undefined;
    switch (button) {
        .number => |num| {
            new_value = value * 10 + num;
        },
        .multiply => |num| {
            new_value = value * num;
        },
        .divide => |num| {
            new_value = value / num;
        },
        .replace => |r| {
            if (value == 0 and r.old == 0) {
                new_value = r.new;
            } else if (value != 0) {
                new_value = 0;

                var old_value = value;
                var mag: u32 = 1;
                while (old_value > 0) {
                    const digit = old_value % 10;
                    if (digit == r.old) {
                        new_value += r.new * mag;
                    } else {
                        new_value += digit * mag;
                    }
                    old_value /= 10;
                    mag *= 10;
                }
            } else {
                new_value = 0;
            }
        },
        .octal => {
            var buf: [8]u8 = undefined;
            const octal_str = try std.fmt.bufPrint(&buf, "{o}", .{value});
            new_value = try std.fmt.parseInt(u32, octal_str, 10);
        },
        .backspace => {
            new_value = value / 10;
        },
    }
    // Display overflow, button does nothing
    if (new_value >= 10_000) {
        new_value = value;
    }
    return new_value;
}

fn press_buttons(buttons: []const Button) !u32 {
    var value: u32 = 0;
    for (buttons) |button| {
        value = try button_value(value, button);
    }
    return value;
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

    const input = std.mem.trimEnd(u8, @embedFile("input.txt"), "\n");
    var input_iter = std.mem.tokenizeScalar(u8, input, ' ');

    // Collect buttons
    var buttons = std.ArrayList(Button).empty;
    defer buttons.deinit(allocator.*);
    while (input_iter.next()) |token| {
        const button = try Button.fromString(token);
        try buttons.append(allocator.*, button);
    }

    // Part 1

    var values_seen = std.array_hash_map.Auto(u32, void).empty;
    defer values_seen.deinit(allocator.*);

    const total_buttons = buttons.items.len;
    for (0..total_buttons) |i| {
        var value = try button_value(0, buttons.items[i]);
        try values_seen.put(allocator.*, value, {});

        for (0..total_buttons) |j| {
            const two_button_buf: [2]Button = .{ buttons.items[i], buttons.items[j] };
            value = try press_buttons(&two_button_buf);
            try values_seen.put(allocator.*, value, {});

            for (0..total_buttons) |k| {
                const three_button_buf: [3]Button = .{ buttons.items[i], buttons.items[j], buttons.items[k] };
                value = try press_buttons(&three_button_buf);
                try values_seen.put(allocator.*, value, {});
            }
        }
    }

    var value_sum: u32 = 0;
    for (values_seen.keys()) |value| {
        value_sum += value;
    }
    try stdout.print("[Part 1] Sum of unique values: {:>8}\n", .{value_sum});

    // Part 2

    while (true) {
        const old_seen_count = values_seen.count();
        for (buttons.items) |button| {
            var new_values = std.ArrayList(u32).empty;
            defer new_values.deinit(allocator.*);

            for (values_seen.keys()) |value| {
                const new_value = try button_value(value, button);
                try new_values.append(allocator.*, new_value);
            }

            for (new_values.items) |new_value| {
                try values_seen.put(allocator.*, new_value, {});
            }
        }

        if (values_seen.count() == old_seen_count) {
            break;
        }
    }

    value_sum = 0;
    for (values_seen.keys()) |value| {
        value_sum += value;
    }
    try stdout.print("[Part 2] Sum of unique values: {:>8}\n", .{value_sum});
}
