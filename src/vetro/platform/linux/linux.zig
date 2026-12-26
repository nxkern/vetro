const std = @import("std");
const c = @import("c");
const builtin = @import("builtin");

const Impl = struct {
    window: ?[*c]c.GtkWidget,
    webview: ?[*c]c.GtkWidget,
    allocator: std.mem.Allocator,
    callback: ?*const fn ([]const u8) void,
    pending_script: ?[:0]const u8,
};

const returnErrors = error{
    WindowsIsNull,
    WebviewIsNull,
    ContentManagerIsNull,
    RegisterContentManagerNameIsFalse,
    ScriptIsNull,
};

pub const Linux = opaque {
    const Self = @This();

    fn create(allocator: std.mem.Allocator) !*Impl {
        const ptr = try allocator.create(Impl);
        ptr.* = .{
            .window = null,
            .webview = null,
            .allocator = allocator,
            .callback = null,
            .pending_script = null,
        };
        return ptr;
    }

    pub fn init(allocator: std.mem.Allocator, window_title: [:0]const u8) !*Self {
        if (c.gtk_init_check(null, null) == 0) return error.GtkInitFailed;
        const impl: *Impl = try create(allocator);
        errdefer allocator.destroy(impl);
        const window = c.gtk_window_new(c.GTK_WINDOW_TOPLEVEL);
        if (window == null) return returnErrors.WindowsIsNull;
        const contentManager = c.webkit_user_content_manager_new() orelse return returnErrors.ContentManagerIsNull;
        if (c.webkit_user_content_manager_register_script_message_handler(contentManager, "vetro") == 0) return returnErrors.RegisterContentManagerNameIsFalse;
        const cb: c.GCallback = @ptrCast(&onDestroy);
        errdefer c.gtk_widget_destroy(window);
        const webview = c.webkit_web_view_new_with_user_content_manager(contentManager);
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
        const msgCb: c.GCallback = @ptrCast(&onMessage);

        _ = c.g_signal_connect_data(
            @ptrCast(contentManager),
            "script-message-received::vetro",
            msgCb,
            @ptrCast(impl),
            null,
            c.G_CONNECT_DEFAULT,
        );
        const scriptCb: c.GCallback = @ptrCast(&onScript);
        _ = c.g_signal_connect_data(
            webview,
            "load-changed",
            scriptCb,
            @ptrCast(impl),
            null,
            c.G_CONNECT_DEFAULT,
        );
        const source = "window.vetro = { postMessage: (msg) => window.webkit.messageHandlers.vetro.postMessage(msg) };";
        const script = c.webkit_user_script_new(
            source,
            c.WEBKIT_USER_CONTENT_INJECT_TOP_FRAME,
            c.WEBKIT_USER_SCRIPT_INJECT_AT_DOCUMENT_START,
            null,
            null,
        ) orelse return returnErrors.ScriptIsNull;
        c.webkit_user_content_manager_add_script(contentManager, script);
        defer c.webkit_user_script_unref(script);
        c.gtk_container_add(@ptrCast(@alignCast(window)), webview);
        c.gtk_window_set_title(@ptrCast(@alignCast(window)), window_title);
        return @ptrCast(impl);
    }

    pub fn eval(self: *Self, script: [:0]const u8) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        impl.pending_script = script;
    }
    pub fn load(self: *Self, html: []const u8) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        const webview = impl.webview orelse return returnErrors.WebviewIsNull;
        const content = try impl.allocator.allocSentinel(u8, html.len, 0);
        defer impl.allocator.free(content);
        @memcpy(content[0..html.len], html);
        c.webkit_web_view_load_html(@ptrCast(@alignCast(webview)), content.ptr, null);
    }

    pub fn bindCallback(self: *Self, cb: ?*const fn ([]const u8) void) void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        impl.callback = cb;
    }

    pub fn loadUri(self: *Self, uri: []const u8, initProcess: std.process.Init) !void {
        const impl: *Impl = @ptrCast(@alignCast(self));
        var buf: [std.fs.max_path_bytes]u8 = undefined;
        const base_dir = if (builtin.mode == .debug) blk: {
            const len = try std.process.currentPath(initProcess.io, &buf);
            break :blk buf[0..len];
        } else blk: {
            const len = try std.process.executableDirPath(initProcess.io, &buf);
            break :blk buf[0..len];
        };
        const index_path = try std.fs.path.join(initProcess.arena.allocator(), &.{ base_dir, uri });
        const fullUri = try std.fmt.allocPrint(impl.allocator, "file://{s}", .{index_path});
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
fn onScript(webview: [*c]c.WebKitWebView, event: c.WebKitLoadEvent, data: c.gpointer) callconv(.c) void {
    const impl: *Impl = @ptrCast(@alignCast(data));
    if (event == c.WEBKIT_LOAD_FINISHED and impl.pending_script != null) {
        c.webkit_web_view_run_javascript(webview, impl.pending_script.?.ptr, null, null, null);
        impl.pending_script = null;
    }
}

fn onMessage(_: [*c]c.WebKitUserContentManager, js_result: ?*c.WebKitJavascriptResult, data: c.gpointer) callconv(.c) void {
    const callback_ptr: *Impl = @ptrCast(@alignCast(data));
    const value = c.webkit_javascript_result_get_js_value(js_result);
    const str = c.jsc_value_to_string(value);
    if (str == null) return;
    defer c.g_free(@ptrCast(str));
    const message: []const u8 = std.mem.span(str);
    if (callback_ptr.callback) |cb| cb(message);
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
