const std = @import("std");
const Io = std.Io;

pub const api = @import("vetro/api.zig");

test {
    std.testing.refAllDecls(@This());
}
