const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;

const vetro = @import("vetro");

pub fn main(init: std.process.Init) !void {
    var dbg_alloc: ?std.heap.DebugAllocator(.{}) = if (builtin.mode == .debug) .init else null;
    defer {
        if (builtin.mode == .debug) {
            const check = dbg_alloc.?.deinit();
            if (check == .leak) std.debug.print("memory leak\n", .{});
        }
    }
    _ = init;
    std.debug.print("init system\n\n", .{});
    const allocator = if (builtin.mode == .debug) dbg_alloc.?.allocator() else std.heap.page_allocator;
    const runtime = vetro.api.runtime;
    const app = try runtime.init(allocator, "vetro");
    try app.loadUri("/home/nxus/Documents/code/vetro/src/vetro/example/scratch/index.html");
    try app.run();
    app.deinit();
}
