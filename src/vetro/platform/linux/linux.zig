const std = @import("std");
const c = @import("c");

const Impl = struct {
    window: ?[*c]c.GtkWidget,
    webview: ?[*c]c.GtkWidget,
    allocator: std.mem.Allocator,
};

const returnErrors = error{
    WindowsIsNull,
    WebviewIsNull,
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

    pub fn init(allocator: std.mem.Allocator, window_title: [:0]const u8) !*Self {
        if (c.gtk_init_check(null, null) == 0) return error.GtkInitFailed;
        std.debug.print("init executed\n", .{});
        const impl: *Impl = try create(allocator);
        errdefer allocator.destroy(impl);
        const window = c.gtk_window_new(c.GTK_WINDOW_TOPLEVEL);
        if (window == null) return returnErrors.WindowsIsNull;
        const cb: c.GCallback = @ptrCast(&onDestroy);
        errdefer c.gtk_widget_destroy(window);
        const webview = c.webkit_web_view_new();
        if (webview == null) return returnErrors.WebviewIsNull;
        impl.window = window;
        impl.webview = webview;
        _ = c.g_signal_connect_data(
            @ptrCast(window),
            "destroy",
            cb,
            @ptrCast(&impl.window),
            null,
            c.G_CONNECT_DEFAULT,
        );

        c.gtk_container_add(@ptrCast(@alignCast(window)), webview);
        c.gtk_window_set_title(@ptrCast(@alignCast(window)), window_title);
        return @ptrCast(impl);
    }

    pub fn load(self: *Self, html: []const u8) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        const webview = impl.webview orelse return returnErrors.WebviewIsNull;
        const content = try impl.allocator.allocSentinel(u8, html.len, 0);
        defer impl.allocator.free(content);
        @memcpy(content[0..html.len], html);
        c.webkit_web_view_load_html(@ptrCast(@alignCast(webview)), content.ptr, null);
    }

    pub fn loadUri(self: *Self, uri: []const u8) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        const fullUri = try std.fmt.allocPrint(impl.allocator, "file://{s}", .{uri});
        defer impl.allocator.free(fullUri);
        const webview = impl.webview orelse return returnErrors.WebviewIsNull;
        const content = try impl.allocator.allocSentinel(u8, fullUri.len, 0);
        defer impl.allocator.free(content);
        @memcpy(content[0..fullUri.len], fullUri);
        c.webkit_web_view_load_uri(@ptrCast(@alignCast(webview)), content.ptr);
    }

    pub fn run(self: *Self) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        const windows = impl.window orelse return returnErrors.WindowsIsNull;
        c.gtk_widget_show_all(windows);
        c.gtk_main();
    }
    pub fn deinit(self: *Self) void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        const windows = impl.window;
        const allocator = impl.allocator;
        if (windows) |w| c.gtk_widget_destroy(w);

        allocator.destroy(impl);
    }
};

fn onDestroy(_: [*c]c.GtkWidget, data: c.gpointer) callconv(.c) void {
    const win_ptr: *?[*c]c.GtkWidget = @ptrCast(@alignCast(data));
    win_ptr.* = null;
    c.gtk_main_quit();
}

test "testing_Linux_lifecycle" {
    const linux = Linux;
    const Timer = struct {
        fn closeWindow(data: c.gpointer) callconv(.c) c.gboolean {
            const win_ptr: *?[*c]c.GtkWidget = @ptrCast(@alignCast(data));
            if (win_ptr.*) |window| c.gtk_widget_destroy(window);
            return 0;
        }
    };

    var dbg_alloc: std.heap.DebugAllocator(.{}) = .init;
    const allocator = dbg_alloc.allocator();

    const app = try linux.init(allocator, "vetro");
    const impl: *Impl = @ptrCast(@alignCast(app));
    try std.testing.expect(impl.window != null);
    try std.testing.expect(impl.webview != null);

    try app.load("<html><body><h1>vetro</h1></body></html>");

    const source_id = c.g_timeout_add(100, Timer.closeWindow, @ptrCast(&impl.window));
    try std.testing.expect(source_id != 0);

    try app.run();

    try std.testing.expect(impl.window == null);

    app.deinit();
    try std.testing.expect(dbg_alloc.deinit() == .ok);
}
