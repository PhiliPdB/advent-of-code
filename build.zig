const std = @import("std");
const Translator = @import("translate_c").Translator;

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Define options for the year and day to run.
    const year = b.option(u16, "year", "The year of the challenge to run");
    const day = b.option(u8, "day", "The day of the challenge to run");

    if (year == null or day == null) {
        std.log.err("Please provide both -Dyear=<year> and -Dday=<day> options.\n", .{});
        return;
    }

    const use_z3 = b.option(bool, "z3", "Link against z3") orelse false;

    // Define constants for executable name and path
    const name = b.fmt("{d:0>4}_day{d:0>2}", .{ year.?, day.? });
    const main_file = b.fmt("{d:0>4}/day{d:0>2}/main.zig", .{ year.?, day.? });
    const main_path = b.path(main_file);

    // Add executable target
    const mod = b.createModule(.{
        .root_source_file = main_path,
        .target = target,
        .optimize = optimize,
    });
    if (use_z3) {
        const translate_c = b.dependency("translate_c", .{});
        const t: Translator = .init(translate_c, .{
            .c_source_file = b.addWriteFiles().add("z3_c.h",
                \\#include <z3.h>
            ),
            .target = target,
            .optimize = optimize,
            .link_system_libs = &.{.{ .name = "z3" }},
        });
        mod.addImport("z3", t.mod);
    }

    const exe = b.addExecutable(.{
        .name = name,
        .root_module = mod,
    });
    b.installArtifact(exe);

    // Add step to directly run the program
    const run_step = b.step("run", "Run the program");
    const run_cmd = b.addRunArtifact(exe);
    run_step.dependOn(&run_cmd.step);
    run_cmd.step.dependOn(b.getInstallStep());

    // Pass through additional arguments
    run_cmd.addPassthruArgs();

    // Step to generate a new day from the template main.zig in templates/
    const generate_step = b.step("generate", "Generate a new year/day");

    const dir = b.fmt("{d:0>4}/day{d:0>2}", .{ year.?, day.? });
    const mkdir_cmd = b.addSystemCommand(&.{ "mkdir", "-p", dir });
    const copy_cmd = b.addSystemCommand(&.{ "cp", "templates/main.zig", main_file });
    copy_cmd.step.dependOn(&mkdir_cmd.step);

    generate_step.dependOn(&copy_cmd.step);
}
