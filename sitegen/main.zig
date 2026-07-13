const std = @import("std");
const server = @import("server.zig");
const site = @import("site.zig");

pub fn main(init: std.process.Init) !void {
    const args = try init.minimal.args.toSlice(init.arena.allocator());

    if (args.len > 1 and std.mem.eql(u8, args[1], "serve")) {
        const root = if (args.len > 2) args[2] else "build";
        const port = if (args.len > 3) try std.fmt.parseInt(u16, args[3], 10) else 8000;
        return server.serve(init.gpa, init.io, root, port);
    }

    if (args.len > 1 and !std.mem.eql(u8, args[1], "build")) {
        std.debug.print("usage: sitegen [build [output-dir] | serve [root-dir] [port]]\n", .{});
        return error.InvalidCommand;
    }

    const output_dir = if (args.len > 2) args[2] else "build";
    const count = try site.generate(init.arena.allocator(), init.io, output_dir);
    std.debug.print("generated {d} pages in {s}/\n", .{ count, output_dir });
}

test {
    _ = @import("markdown.zig");
    _ = @import("server.zig");
    _ = @import("site.zig");
}
