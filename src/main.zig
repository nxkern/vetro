const std = @import("std");
const builtin = @import("builtin");
const Io = std.Io;

const vetro = @import("vetro");

fn cbTest(message: []const u8) void {
    std.debug.print("message from callback: {s}", .{message});
}

pub fn main(init: std.process.Init) !void {
    var dbg_alloc: ?std.heap.DebugAllocator(.{}) = if (builtin.mode == .debug) .init else null;
    defer {
        if (builtin.mode == .debug) {
            const check = dbg_alloc.?.deinit();
            if (check == .leak) std.debug.print("memory leak\n", .{});
        }
    }
    std.debug.print("init system\n\n", .{});
    const script = "const title = document.getElementById('title'); title.style.color = 'blue'";
    const allocator = if (builtin.mode == .debug) dbg_alloc.?.allocator() else std.heap.page_allocator;
    const runtime = vetro.api.runtime;
    const app = try runtime.init(allocator, "vetro");
    try app.loadUri("/src/vetro/example/scratch/index.html", init);
    app.bindCallback(cbTest);
    try app.eval(script);
    try app.run();
    app.deinit();
}
