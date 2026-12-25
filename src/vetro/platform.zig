const std = @import("std");
const builtin = @import("builtin");

pub const Platform = struct {
    pub fn Build(built: std.Target.Os.Tag) type {
        return switch (built) {
            .linux => @import("platform/linux/linux.zig").Linux,
            else => @compileError("operating system not supported"),
        };
    }
};
