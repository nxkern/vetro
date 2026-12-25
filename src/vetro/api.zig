const platform = @import("platform.zig").Platform;

const builtin = @import("builtin");

pub const runtime = platform.Build(builtin.os.tag);

test {
    _ = switch (builtin.os.tag) {
        .linux => @import("platform/linux/linux.zig"),
        else => {},
    };
}
