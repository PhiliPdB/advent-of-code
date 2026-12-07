const std = @import("std");
const z3 = @import("z3");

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

fn getVar(
    allocator: *const std.mem.Allocator,
    ctx: z3.Z3_context,
    name: []const u8,
    coord: []const u8,
    vars: *std.StringHashMap(z3.Z3_ast),
) !z3.Z3_ast {
    const name_parts = [_][]const u8{ name, coord };
    const full_name = try std.mem.concat(allocator.*, u8, &name_parts);

    if (vars.get(full_name)) |existing_var| {
        return existing_var;
    } else {
        const ty = z3.Z3_mk_real_sort(ctx);
        const var_name = z3.Z3_mk_string_symbol(ctx, full_name.ptr);
        const z3_var = z3.Z3_mk_const(ctx, var_name, ty);

        try vars.put(full_name, z3_var);
        return z3_var;
    }
}

fn getValue(ctx: z3.Z3_context, model: z3.Z3_model, ast: z3.Z3_ast) i32 {
    var model_var: z3.Z3_ast = undefined;
    _ = z3.Z3_model_eval(ctx, model, ast, true, &model_var);

    const value: f64 = z3.Z3_get_numeral_double(ctx, model_var);
    return @intFromFloat(value);
}

fn addConstraint(
    allocator: *const std.mem.Allocator,
    name: []const u8,
    instruction: Instruction,
    ctx: z3.Z3_context,
    vars: *std.StringHashMap(z3.Z3_ast),
    solver: z3.Z3_solver,
) !void {
    const name_x = try getVar(allocator, ctx, name, "_x", vars);
    const name_y = try getVar(allocator, ctx, name, "_y", vars);

    switch (instruction) {
        .location => |loc| {
            const x_val = z3.Z3_mk_int(ctx, loc.x, z3.Z3_mk_int_sort(ctx));
            const y_val = z3.Z3_mk_int(ctx, loc.y, z3.Z3_mk_int_sort(ctx));

            const x_eq = z3.Z3_mk_eq(ctx, name_x, x_val);
            z3.Z3_solver_assert(ctx, solver, x_eq);
            const y_eq = z3.Z3_mk_eq(ctx, name_y, y_val);
            z3.Z3_solver_assert(ctx, solver, y_eq);
        },
        .offset => |off| {
            const from_x = try getVar(allocator, ctx, off.from, "_x", vars);
            const from_y = try getVar(allocator, ctx, off.from, "_y", vars);

            const dx_ast = z3.Z3_mk_int(ctx, off.dx, z3.Z3_mk_int_sort(ctx));
            const dy_ast = z3.Z3_mk_int(ctx, off.dy, z3.Z3_mk_int_sort(ctx));

            const new_x = z3.Z3_mk_add(ctx, 2, &[_]z3.Z3_ast{ from_x, dx_ast });
            const new_y = z3.Z3_mk_add(ctx, 2, &[_]z3.Z3_ast{ from_y, dy_ast });

            const x_eq = z3.Z3_mk_eq(ctx, name_x, new_x);
            z3.Z3_solver_assert(ctx, solver, x_eq);
            const y_eq = z3.Z3_mk_eq(ctx, name_y, new_y);
            z3.Z3_solver_assert(ctx, solver, y_eq);
        },
        .between => |btw| {
            const a_x = try getVar(allocator, ctx, btw.a, "_x", vars);
            const a_y = try getVar(allocator, ctx, btw.a, "_y", vars);
            const b_x = try getVar(allocator, ctx, btw.b, "_x", vars);
            const b_y = try getVar(allocator, ctx, btw.b, "_y", vars);

            const mid_x = z3.Z3_mk_div(
                ctx,
                z3.Z3_mk_add(ctx, 2, &[_]z3.Z3_ast{ a_x, b_x }),
                z3.Z3_mk_int(ctx, 2, z3.Z3_mk_int_sort(ctx)),
            );
            const mid_y = z3.Z3_mk_div(
                ctx,
                z3.Z3_mk_add(ctx, 2, &[_]z3.Z3_ast{ a_y, b_y }),
                z3.Z3_mk_int(ctx, 2, z3.Z3_mk_int_sort(ctx)),
            );

            const x_eq = z3.Z3_mk_eq(ctx, name_x, mid_x);
            z3.Z3_solver_assert(ctx, solver, x_eq);
            const y_eq = z3.Z3_mk_eq(ctx, name_y, mid_y);
            z3.Z3_solver_assert(ctx, solver, y_eq);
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

    // Setup Z3
    const cfg = z3.Z3_mk_config();
    const ctx = z3.Z3_mk_context(cfg);
    defer z3.Z3_del_context(ctx);
    z3.Z3_del_config(cfg);

    const solver = z3.Z3_mk_solver(ctx);
    var vars = std.StringHashMap(z3.Z3_ast).init(allocator.*);
    defer vars.deinit();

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

        try addConstraint(
            allocator,
            location_instruction.name,
            location_instruction.instruction,
            ctx,
            &vars,
            solver,
        );
    }

    const shovel_coord = try getCoordinate("SHOVEL", &instructions);
    try stdout.print("[Part 1] SHOVEL is at: {},{}\n", .{ shovel_coord.x, shovel_coord.y });

    // Z3 solving
    _ = z3.Z3_solver_check(ctx, solver);
    const model = z3.Z3_solver_get_model(ctx, solver);

    const x_x = getValue(ctx, model, vars.get("X_x").?);
    const x_y = getValue(ctx, model, vars.get("X_y").?);
    try stdout.print("[Part 2] X is at: {},{}\n", .{ x_x, x_y });
}
