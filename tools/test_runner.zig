const std = @import("std");
const builtin = @import("builtin");

pub fn main(init: std.process.Init) !void {
    std.testing.io_instance = .init(init.gpa, .{
        .argv0 = .init(init.minimal.args),
        .environ = init.minimal.environ,
    });
    defer std.testing.io_instance.deinit();

    var passed: usize = 0;
    var failed: usize = 0;

    for (builtin.test_functions) |t| {
        std.testing.allocator_instance = .init(std.heap.page_allocator, .{});

        const result = t.func();
        const leaks = std.testing.allocator_instance.deinit();

        if (leaks > 0) {
            std.debug.print("\x1b[31m✗ {s} ({d} memory leak(s))\x1b[0m\n", .{ t.name, leaks });
            failed += 1;
            continue;
        }

        if (result) |_| {
            std.debug.print("\x1b[32m✓ {s}\x1b[0m\n", .{t.name});
            passed += 1;
        } else |err| {
            std.debug.print("\x1b[31m✗ {s} -> {s}\x1b[0m\n", .{ t.name, @errorName(err) });
            failed += 1;
            if (@errorReturnTrace()) |trace| {
                std.debug.dumpErrorReturnTrace(trace);
            }
        }
    }

    const total = passed + failed;
    if (failed == 0) {
        std.debug.print("\n\x1b[32m{d}/{d} tests passed!\x1b[0m\n", .{ passed, total });
    } else {
        std.debug.print("\n\x1b[31m{d}/{d} tests passed ({d} failed)\x1b[0m\n", .{ passed, total, failed });
        std.process.exit(1);
    }
}
