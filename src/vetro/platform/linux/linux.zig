const std = @import("std");
const c = @import("c");

const Impl = struct {
    window: ?[*c]c.GtkWidget,
    webview: ?[*c]c.GtkWidget,
    allocator: std.mem.Allocator,
};

pub const Linux = opaque {
    const Self = @This();

    fn create(allocator: std.mem.Allocator) !*Impl {
        const ptr = try allocator.create(Impl);
        ptr.* = .{
            .window = null,
            .webview = null,
            .allocator = allocator,
        };
        return ptr;
    }

    pub fn init(allocator: std.mem.Allocator) !*Self {
        if (c.gtk_init_check(null, null) == 0) return error.GtkInitFailed;
        std.debug.print("init executed\n", .{});
        const impl: *Impl = try create(allocator);
        errdefer allocator.destroy(impl);
        return @ptrCast(impl);
    }
    pub fn load(self: *Self) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        _ = impl;
        std.debug.print("load executed\n", .{});
    }

    pub fn run(self: *Self) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        _ = impl;
        std.debug.print("run executed\n", .{});
    }
    pub fn deinit(self: *Self) void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        impl.allocator.destroy(impl);
        std.debug.print("deinit executed\n", .{});
    }
};

test "testing_Linux_create" {
    const linux = Linux;

    var dbg_alloc: std.heap.DebugAllocator(.{}) = .init;

    const allocator = dbg_alloc.allocator();

    const app = try linux.init(allocator);
    try app.run();
    app.deinit();
    try std.testing.expect(dbg_alloc.deinit() == .ok);
}
