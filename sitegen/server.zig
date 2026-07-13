const std = @import("std");

const Allocator = std.mem.Allocator;
const Dir = std.Io.Dir;
const Io = std.Io;
const net = std.Io.net;

pub fn serve(gpa: Allocator, io: Io, root: []const u8, port: u16) !void {
    const address = try net.IpAddress.parseIp4("127.0.0.1", port);
    var listener = try address.listen(io, .{ .reuse_address = true });
    defer listener.deinit(io);

    std.debug.print("serving {s}/ at http://127.0.0.1:{d}/\n", .{ root, port });
    while (true) {
        const stream = try listener.accept(io);
        handleConnection(gpa, io, root, stream) catch |err| {
            std.log.warn("preview request failed: {s}", .{@errorName(err)});
        };
    }
}

fn handleConnection(gpa: Allocator, io: Io, root: []const u8, stream: net.Stream) !void {
    defer stream.close(io);

    var read_buffer: [16 * 1024]u8 = undefined;
    var write_buffer: [16 * 1024]u8 = undefined;
    var reader = stream.reader(io, &read_buffer);
    var writer = stream.writer(io, &write_buffer);
    var http_server: std.http.Server = .init(&reader.interface, &writer.interface);

    var request = http_server.receiveHead() catch |err| switch (err) {
        error.HttpConnectionClosing => return,
        else => |e| return e,
    };

    var arena_state = std.heap.ArenaAllocator.init(gpa);
    defer arena_state.deinit();
    try serveRequest(arena_state.allocator(), io, root, &request);
}

fn serveRequest(allocator: Allocator, io: Io, root: []const u8, request: *std.http.Server.Request) !void {
    if (request.head.method != .GET and request.head.method != .HEAD) {
        return request.respond("method not allowed\n", .{
            .status = .method_not_allowed,
            .extra_headers = &.{.{ .name = "Content-Type", .value = "text/plain; charset=utf-8" }},
        });
    }

    const target = try decodeTarget(allocator, request.head.target);
    const relative = target[1..];
    const candidates = try candidatePaths(allocator, relative);

    for (candidates) |candidate| {
        const path = try std.fs.path.join(allocator, &.{ root, candidate });
        const contents = Dir.cwd().readFileAlloc(io, path, allocator, .limited(32 * 1024 * 1024)) catch |err| switch (err) {
            error.FileNotFound, error.IsDir => continue,
            else => |e| return e,
        };
        return request.respond(contents, .{
            .extra_headers = &.{
                .{ .name = "Content-Type", .value = contentType(candidate) },
                .{ .name = "Cache-Control", .value = "no-cache" },
            },
        });
    }

    const not_found_path = try std.fs.path.join(allocator, &.{ root, "404.html" });
    const not_found = Dir.cwd().readFileAlloc(io, not_found_path, allocator, .limited(1024 * 1024)) catch "not found\n";
    return request.respond(not_found, .{
        .status = .not_found,
        .extra_headers = &.{.{ .name = "Content-Type", .value = "text/html; charset=utf-8" }},
    });
}

fn decodeTarget(allocator: Allocator, raw_target: []const u8) ![]u8 {
    const query = std.mem.indexOfScalar(u8, raw_target, '?') orelse raw_target.len;
    const raw_path = raw_target[0..query];
    if (raw_path.len == 0 or raw_path[0] != '/') return error.InvalidTarget;

    var decoded: std.ArrayList(u8) = .empty;
    errdefer decoded.deinit(allocator);
    var index: usize = 0;
    while (index < raw_path.len) {
        if (raw_path[index] == '%') {
            if (index + 2 >= raw_path.len) return error.InvalidTarget;
            const high = hexValue(raw_path[index + 1]) orelse return error.InvalidTarget;
            const low = hexValue(raw_path[index + 2]) orelse return error.InvalidTarget;
            try decoded.append(allocator, high * 16 + low);
            index += 3;
        } else {
            try decoded.append(allocator, raw_path[index]);
            index += 1;
        }
    }

    if (std.mem.indexOfScalar(u8, decoded.items, 0) != null or std.mem.indexOfScalar(u8, decoded.items, '\\') != null) return error.InvalidTarget;
    var parts = std.mem.splitScalar(u8, decoded.items, '/');
    while (parts.next()) |part| {
        if (std.mem.eql(u8, part, "..")) return error.InvalidTarget;
    }
    return decoded.toOwnedSlice(allocator);
}

fn candidatePaths(allocator: Allocator, relative: []const u8) ![]const []const u8 {
    var candidates: std.ArrayList([]const u8) = .empty;
    if (relative.len == 0) {
        try candidates.append(allocator, "index.html");
    } else if (relative[relative.len - 1] == '/') {
        try candidates.append(allocator, try std.fmt.allocPrint(allocator, "{s}index.html", .{relative}));
    } else if (std.fs.path.extension(relative).len > 0) {
        try candidates.append(allocator, relative);
    } else {
        try candidates.append(allocator, try std.fmt.allocPrint(allocator, "{s}.html", .{relative}));
        try candidates.append(allocator, try std.fmt.allocPrint(allocator, "{s}/index.html", .{relative}));
    }
    return candidates.toOwnedSlice(allocator);
}

fn hexValue(byte: u8) ?u8 {
    return switch (byte) {
        '0'...'9' => byte - '0',
        'a'...'f' => byte - 'a' + 10,
        'A'...'F' => byte - 'A' + 10,
        else => null,
    };
}

fn contentType(path: []const u8) []const u8 {
    const extension = std.fs.path.extension(path);
    if (std.mem.eql(u8, extension, ".html")) return "text/html; charset=utf-8";
    if (std.mem.eql(u8, extension, ".css")) return "text/css; charset=utf-8";
    if (std.mem.eql(u8, extension, ".js")) return "text/javascript; charset=utf-8";
    if (std.mem.eql(u8, extension, ".xml")) return "application/atom+xml; charset=utf-8";
    if (std.mem.eql(u8, extension, ".svg")) return "image/svg+xml";
    if (std.mem.eql(u8, extension, ".png")) return "image/png";
    if (std.mem.eql(u8, extension, ".jpg") or std.mem.eql(u8, extension, ".jpeg")) return "image/jpeg";
    if (std.mem.eql(u8, extension, ".gif")) return "image/gif";
    if (std.mem.eql(u8, extension, ".ico")) return "image/x-icon";
    if (std.mem.eql(u8, extension, ".woff2")) return "font/woff2";
    return "application/octet-stream";
}

test "preview paths are decoded and traversal is rejected" {
    const allocator = std.testing.allocator;
    const decoded = try decodeTarget(allocator, "/docs/System%20Context.svg?cache=1");
    defer allocator.free(decoded);
    try std.testing.expectEqualStrings("/docs/System Context.svg", decoded);
    try std.testing.expectError(error.InvalidTarget, decodeTarget(allocator, "/docs/%2e%2e/secret"));
}

test "extensionless routes fall back to generated HTML" {
    const allocator = std.testing.allocator;
    const paths = try candidatePaths(allocator, "docs/coordinate-systems");
    defer {
        for (paths) |path| allocator.free(path);
        allocator.free(paths);
    }
    try std.testing.expectEqualStrings("docs/coordinate-systems.html", paths[0]);
    try std.testing.expectEqualStrings("docs/coordinate-systems/index.html", paths[1]);
}
