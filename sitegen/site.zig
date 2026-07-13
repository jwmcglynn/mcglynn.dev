const std = @import("std");
const markdown = @import("markdown.zig");

const Allocator = std.mem.Allocator;
const ByteList = std.ArrayList(u8);
const Dir = std.Io.Dir;
const Io = std.Io;

const Kind = enum {
    home,
    post,
    doc,
    page,
};

const Page = struct {
    title: []const u8,
    route: []const u8,
    kind: Kind,
    summary: []const u8 = "",
    date: []const u8 = "",
    updated: []const u8 = "",
    order: u32 = 100,
    draft: bool = false,
    source_path: []const u8,
    body: []const u8,
};

pub fn generate(allocator: Allocator, io: Io, output_dir: []const u8) !usize {
    const cwd = Dir.cwd();
    var pages: std.ArrayList(Page) = .empty;
    defer pages.deinit(allocator);

    try loadPages(&pages, allocator, io, "blog");
    try loadPages(&pages, allocator, io, "docs/docs");
    try validatePages(pages.items);

    try cwd.deleteTree(io, output_dir);
    try cwd.createDirPath(io, output_dir);

    try copyStatic(allocator, io, output_dir);
    try copyRootFile(allocator, io, output_dir, "CNAME");

    var posts: std.ArrayList(*const Page) = .empty;
    defer posts.deinit(allocator);
    var docs: std.ArrayList(*const Page) = .empty;
    defer docs.deinit(allocator);

    for (pages.items) |*page| {
        switch (page.kind) {
            .post => try posts.append(allocator, page),
            .doc => try docs.append(allocator, page),
            else => {},
        }
    }
    std.sort.insertion(*const Page, posts.items, {}, postBefore);
    std.sort.insertion(*const Page, docs.items, {}, docBefore);

    var written: usize = 0;
    for (pages.items) |*page| {
        const asset_base = if (std.mem.eql(u8, page.route, "/"))
            "/media"
        else
            try std.fmt.allocPrint(allocator, "/media{s}", .{page.route});
        const loc_chart_csv = if (try markdown.locChartDataAsset(page.body)) |asset|
            try readPageAsset(allocator, io, page, asset, 256 * 1024)
        else
            null;
        const body = try markdown.render(allocator, page.body, .{
            .asset_base = asset_base,
            .loc_chart_csv = loc_chart_csv,
        });
        const document = try renderPage(allocator, page, body, posts.items, docs.items);
        try writeRoute(allocator, io, output_dir, page.route, document);
        try copyPageAssets(allocator, io, output_dir, page);
        written += 1;
    }

    const archive = try renderArchive(allocator, posts.items);
    try writeRoute(allocator, io, output_dir, "/archive", archive);
    written += 1;

    const not_found = try renderNotFound(allocator);
    try writeFile(allocator, io, output_dir, "404.html", not_found);
    written += 1;

    const feed = try renderAtomFeed(allocator, posts.items);
    try writeFile(allocator, io, output_dir, "atom.xml", feed);

    return written;
}

fn loadPages(pages: *std.ArrayList(Page), allocator: Allocator, io: Io, root_path: []const u8) !void {
    const cwd = Dir.cwd();
    var root = try cwd.openDir(io, root_path, .{ .iterate = true });
    defer root.close(io);

    var walker = try root.walk(allocator);
    defer walker.deinit();

    while (try walker.next(io)) |entry| {
        if (entry.kind != .file or !std.mem.eql(u8, std.fs.path.extension(entry.path), ".md")) continue;

        const source_path = try std.fs.path.join(allocator, &.{ root_path, entry.path });
        const source = try cwd.readFileAlloc(io, source_path, allocator, .limited(4 * 1024 * 1024));
        const page = try parsePage(source_path, source);
        if (!page.draft) try pages.append(allocator, page);
    }
}

fn parsePage(source_path: []const u8, source: []const u8) !Page {
    if (!std.mem.startsWith(u8, source, "---\n")) {
        std.log.err("{s}: missing front matter", .{source_path});
        return error.MissingFrontMatter;
    }
    const close_relative = std.mem.indexOf(u8, source[4..], "\n---\n") orelse {
        std.log.err("{s}: unterminated front matter", .{source_path});
        return error.UnterminatedFrontMatter;
    };
    const close = close_relative + 4;
    const header = source[4..close];
    const body = source[close + 5 ..];

    var title: ?[]const u8 = null;
    var route: ?[]const u8 = null;
    var kind: ?Kind = null;
    var summary: []const u8 = "";
    var date: []const u8 = "";
    var updated: []const u8 = "";
    var order: u32 = 100;
    var draft = false;

    var lines = std.mem.splitScalar(u8, header, '\n');
    while (lines.next()) |raw_line| {
        const line = std.mem.trim(u8, raw_line, " \t\r");
        if (line.len == 0) continue;
        const colon = std.mem.indexOfScalar(u8, line, ':') orelse {
            std.log.err("{s}: malformed metadata line: {s}", .{ source_path, line });
            return error.InvalidMetadata;
        };
        const key = std.mem.trim(u8, line[0..colon], " \t");
        const value = unquote(std.mem.trim(u8, line[colon + 1 ..], " \t"));

        if (std.mem.eql(u8, key, "title")) {
            title = value;
        } else if (std.mem.eql(u8, key, "route")) {
            route = value;
        } else if (std.mem.eql(u8, key, "kind")) {
            kind = std.meta.stringToEnum(Kind, value) orelse return error.InvalidKind;
        } else if (std.mem.eql(u8, key, "summary")) {
            summary = value;
        } else if (std.mem.eql(u8, key, "date")) {
            date = value;
        } else if (std.mem.eql(u8, key, "updated")) {
            updated = value;
        } else if (std.mem.eql(u8, key, "order")) {
            order = try std.fmt.parseInt(u32, value, 10);
        } else if (std.mem.eql(u8, key, "draft")) {
            if (std.mem.eql(u8, value, "true")) draft = true else if (!std.mem.eql(u8, value, "false")) return error.InvalidBoolean;
        } else {
            std.log.err("{s}: unsupported metadata key: {s}", .{ source_path, key });
            return error.UnsupportedMetadata;
        }
    }

    const final_title = title orelse return error.MissingTitle;
    const final_route = route orelse return error.MissingRoute;
    const final_kind = kind orelse return error.MissingKind;
    if (!isSafeRoute(final_route)) return error.InvalidRoute;
    if (final_kind == .post and date.len != 10) return error.MissingPostDate;

    return .{
        .title = final_title,
        .route = final_route,
        .kind = final_kind,
        .summary = summary,
        .date = date,
        .updated = updated,
        .order = order,
        .draft = draft,
        .source_path = source_path,
        .body = body,
    };
}

fn unquote(value: []const u8) []const u8 {
    if (value.len >= 2 and ((value[0] == '"' and value[value.len - 1] == '"') or (value[0] == '\'' and value[value.len - 1] == '\''))) {
        return value[1 .. value.len - 1];
    }
    return value;
}

fn isSafeRoute(route: []const u8) bool {
    if (route.len == 0 or route[0] != '/' or std.mem.startsWith(u8, route, "//")) return false;
    if (route.len > 1 and route[route.len - 1] == '/') return false;
    if (std.mem.indexOf(u8, route, "..") != null or std.mem.indexOfScalar(u8, route, '?') != null or std.mem.indexOfScalar(u8, route, '#') != null) return false;
    return !std.mem.endsWith(u8, route, ".html");
}

fn validatePages(pages: []const Page) !void {
    var home_count: usize = 0;
    for (pages, 0..) |page, index| {
        if (page.kind == .home) home_count += 1;
        if (std.mem.eql(u8, page.route, "/archive")) return error.ReservedRoute;
        for (pages[index + 1 ..]) |other| {
            if (std.mem.eql(u8, page.route, other.route)) {
                std.log.err("duplicate route {s}: {s} and {s}", .{ page.route, page.source_path, other.source_path });
                return error.DuplicateRoute;
            }
        }
    }
    if (home_count != 1) return error.ExpectedOneHomePage;
}

fn postBefore(_: void, lhs: *const Page, rhs: *const Page) bool {
    return std.mem.order(u8, lhs.date, rhs.date) == .gt;
}

fn docBefore(_: void, lhs: *const Page, rhs: *const Page) bool {
    if (lhs.order != rhs.order) return lhs.order < rhs.order;
    return std.mem.order(u8, lhs.title, rhs.title) == .lt;
}

fn renderPage(
    allocator: Allocator,
    page: *const Page,
    body: []const u8,
    posts: []const *const Page,
    docs: []const *const Page,
) ![]u8 {
    var content: ByteList = .empty;
    defer content.deinit(allocator);

    switch (page.kind) {
        .home => {
            try content.appendSlice(allocator, "<main class=\"home\"><section class=\"home-intro prose\">");
            try content.appendSlice(allocator, body);
            try content.appendSlice(allocator, "</section><section class=\"home-section\"><div class=\"section-heading\"><h2>Writing</h2><a href=\"/archive\">View archive</a></div>");
            try renderPostList(&content, allocator, posts, 4);
            try content.appendSlice(allocator, "</section><section class=\"home-section\"><div class=\"section-heading\"><h2>Technical notes</h2><a href=\"/docs\">Browse docs</a></div>");
            try renderDocList(&content, allocator, docs, 4);
            try content.appendSlice(allocator, "</section></main>");
        },
        .doc => {
            try content.appendSlice(allocator, "<main class=\"docs-layout\">");
            try renderDocsNav(&content, allocator, docs, page.route);
            try content.appendSlice(allocator, "<article class=\"article prose\">");
            try renderArticleHeader(&content, allocator, page);
            try content.appendSlice(allocator, body);
            try content.appendSlice(allocator, "</article></main>");
        },
        .post, .page => {
            try content.appendSlice(allocator, "<main class=\"article-shell\"><article class=\"article prose\">");
            try renderArticleHeader(&content, allocator, page);
            try content.appendSlice(allocator, body);
            try content.appendSlice(allocator, "</article></main>");
        },
    }

    return renderShell(
        allocator,
        page.title,
        page.summary,
        page.route,
        content.items,
        hasMath(body),
        hasLocChart(body),
    );
}

fn renderArticleHeader(out: *ByteList, allocator: Allocator, page: *const Page) !void {
    try out.appendSlice(allocator, "<header class=\"article-header\">");
    if (page.date.len > 0) {
        try out.appendSlice(allocator, "<time datetime=\"");
        try markdown.writeEscaped(out, allocator, page.date);
        try out.appendSlice(allocator, "\">");
        try markdown.writeEscaped(out, allocator, page.date);
        try out.appendSlice(allocator, "</time>");
    } else if (page.kind == .doc) {
        try out.appendSlice(allocator, "<p class=\"eyebrow\">Technical note</p>");
    }
    try out.appendSlice(allocator, "<h1>");
    try markdown.writeEscaped(out, allocator, page.title);
    try out.appendSlice(allocator, "</h1>");
    if (page.summary.len > 0) {
        try out.appendSlice(allocator, "<p class=\"article-summary\">");
        try markdown.writeEscaped(out, allocator, page.summary);
        try out.appendSlice(allocator, "</p>");
    }
    if (page.updated.len > 0) {
        try out.appendSlice(allocator, "<p class=\"updated\">Updated ");
        try markdown.writeEscaped(out, allocator, page.updated);
        try out.appendSlice(allocator, "</p>");
    }
    try out.appendSlice(allocator, "</header>");
}

fn renderPostList(out: *ByteList, allocator: Allocator, posts: []const *const Page, limit: usize) !void {
    try out.appendSlice(allocator, "<ol class=\"post-list\">");
    for (posts[0..@min(posts.len, limit)]) |post| {
        try out.appendSlice(allocator, "<li><a href=\"");
        try markdown.writeEscaped(out, allocator, post.route);
        try out.appendSlice(allocator, "\"><span>");
        try markdown.writeEscaped(out, allocator, post.title);
        try out.appendSlice(allocator, "</span><time datetime=\"");
        try markdown.writeEscaped(out, allocator, post.date);
        try out.appendSlice(allocator, "\">");
        try markdown.writeEscaped(out, allocator, post.date);
        try out.appendSlice(allocator, "</time></a>");
        if (post.summary.len > 0) {
            try out.appendSlice(allocator, "<p>");
            try markdown.writeEscaped(out, allocator, post.summary);
            try out.appendSlice(allocator, "</p>");
        }
        try out.appendSlice(allocator, "</li>");
    }
    try out.appendSlice(allocator, "</ol>");
}

fn renderDocList(out: *ByteList, allocator: Allocator, docs: []const *const Page, limit: usize) !void {
    try out.appendSlice(allocator, "<ul class=\"doc-list\">");
    var written: usize = 0;
    for (docs) |doc| {
        if (std.mem.eql(u8, doc.route, "/docs") or std.mem.eql(u8, doc.route, "/docs/about-docs")) continue;
        try out.appendSlice(allocator, "<li><a href=\"");
        try markdown.writeEscaped(out, allocator, doc.route);
        try out.appendSlice(allocator, "\"><span>");
        try markdown.writeEscaped(out, allocator, doc.title);
        try out.appendSlice(allocator, "</span>");
        if (doc.summary.len > 0) {
            try out.appendSlice(allocator, "<small>");
            try markdown.writeEscaped(out, allocator, doc.summary);
            try out.appendSlice(allocator, "</small>");
        }
        try out.appendSlice(allocator, "</a></li>");
        written += 1;
        if (written == limit) break;
    }
    try out.appendSlice(allocator, "</ul>");
}

fn renderDocsNav(out: *ByteList, allocator: Allocator, docs: []const *const Page, active_route: []const u8) !void {
    try out.appendSlice(allocator, "<aside class=\"docs-nav\" aria-label=\"Documentation\"><p>Docs</p><nav><ul>");
    for (docs) |doc| {
        try out.appendSlice(allocator, "<li><a href=\"");
        try markdown.writeEscaped(out, allocator, doc.route);
        try out.append(allocator, '"');
        if (std.mem.eql(u8, doc.route, active_route)) try out.appendSlice(allocator, " aria-current=\"page\"");
        try out.append(allocator, '>');
        try markdown.writeEscaped(out, allocator, doc.title);
        try out.appendSlice(allocator, "</a></li>");
    }
    try out.appendSlice(allocator, "</ul></nav></aside>");
}

fn renderArchive(allocator: Allocator, posts: []const *const Page) ![]u8 {
    var content: ByteList = .empty;
    defer content.deinit(allocator);
    try content.appendSlice(allocator, "<main class=\"article-shell\"><section class=\"article\"><header class=\"article-header\"><p class=\"eyebrow\">mcglynn.dev</p><h1>Writing archive</h1></header>");
    try renderPostList(&content, allocator, posts, posts.len);
    try content.appendSlice(allocator, "</section></main>");
    return renderShell(allocator, "Writing archive", "All writing published on mcglynn.dev.", "/archive", content.items, false, false);
}

fn renderNotFound(allocator: Allocator) ![]u8 {
    const content =
        "<main class=\"not-found\"><p class=\"error-code\">404</p><h1>That page is not here.</h1>" ++
        "<p>The address may have changed, or the page may never have existed.</p>" ++
        "<p><a class=\"text-link\" href=\"/\">Return to mcglynn.dev</a></p></main>";
    return renderShell(allocator, "Page not found", "The requested page was not found.", "/404", content, false, false);
}

fn renderShell(
    allocator: Allocator,
    title: []const u8,
    summary: []const u8,
    route: []const u8,
    content: []const u8,
    include_math: bool,
    include_loc_chart: bool,
) ![]u8 {
    var out: ByteList = .empty;
    errdefer out.deinit(allocator);

    try out.appendSlice(allocator, "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\"><meta name=\"viewport\" content=\"width=device-width,initial-scale=1\">");
    try out.appendSlice(allocator, "<meta name=\"color-scheme\" content=\"light dark\"><title>");
    try markdown.writeEscaped(&out, allocator, title);
    try out.appendSlice(allocator, " | mcglynn.dev</title><meta name=\"description\" content=\"");
    try markdown.writeEscaped(&out, allocator, summary);
    try out.appendSlice(allocator, "\"><link rel=\"canonical\" href=\"https://mcglynn.dev");
    try markdown.writeEscaped(&out, allocator, route);
    try out.appendSlice(allocator, "\"><link rel=\"icon\" type=\"image/jpeg\" href=\"/img/jeff-mcglynn.jpg\"><link rel=\"alternate\" type=\"application/atom+xml\" title=\"mcglynn.dev\" href=\"/atom.xml\"><link rel=\"stylesheet\" href=\"/site.css\">");
    if (include_math) {
        try out.appendSlice(allocator, "<link rel=\"stylesheet\" href=\"/vendor/katex/katex.min.css\">");
    }
    if (include_loc_chart) {
        try out.appendSlice(allocator, "<link rel=\"stylesheet\" href=\"/vendor/loc-chart/loc-chart.css\">");
    }
    try out.appendSlice(allocator, "</head><body><a class=\"skip-link\" href=\"#main-content\">Skip to content</a><header class=\"site-header\"><div class=\"header-inner\"><a class=\"brand\" href=\"/\"><img src=\"/img/jeff-mcglynn.jpg\" alt=\"\" width=\"32\" height=\"32\"><span>mcglynn.dev</span></a><nav aria-label=\"Primary\"><a href=\"/\">Writing</a><a href=\"/docs\">Docs</a><a href=\"https://github.com/jwmcglynn\">GitHub</a></nav></div></header><div id=\"main-content\">");
    try out.appendSlice(allocator, content);
    try out.appendSlice(allocator, "</div><footer class=\"site-footer\"><div><span>&copy; 2026 Jeff McGlynn</span><span>Software, graphics, systems.</span></div></footer>");
    if (include_math) {
        try out.appendSlice(allocator, "<script defer src=\"/vendor/katex/katex.min.js\"></script><script defer src=\"/vendor/katex/auto-render.min.js\"></script><script defer src=\"/vendor/katex/math.js\"></script>");
    }
    if (include_loc_chart) {
        try out.appendSlice(allocator, "<script type=\"module\" src=\"/vendor/loc-chart/loc-chart.js\"></script>");
    }
    try out.appendSlice(allocator, "</body></html>\n");
    return out.toOwnedSlice(allocator);
}

fn hasMath(body: []const u8) bool {
    return std.mem.indexOf(u8, body, "\\(") != null or std.mem.indexOf(u8, body, "\\[") != null;
}

fn hasLocChart(body: []const u8) bool {
    return std.mem.indexOf(u8, body, "<figure class=\"loc-chart\"") != null;
}

fn renderAtomFeed(allocator: Allocator, posts: []const *const Page) ![]u8 {
    var out: ByteList = .empty;
    errdefer out.deinit(allocator);
    const updated = if (posts.len > 0) posts[0].date else "2026-01-01";

    try out.appendSlice(allocator, "<?xml version=\"1.0\" encoding=\"utf-8\"?>\n<feed xmlns=\"http://www.w3.org/2005/Atom\">\n<title>mcglynn.dev</title><id>https://mcglynn.dev/</id><link href=\"https://mcglynn.dev/atom.xml\" rel=\"self\"/><link href=\"https://mcglynn.dev/\"/><updated>");
    try markdown.writeEscaped(&out, allocator, updated);
    try out.appendSlice(allocator, "T00:00:00Z</updated>\n");
    for (posts) |post| {
        try out.appendSlice(allocator, "<entry><title>");
        try markdown.writeEscaped(&out, allocator, post.title);
        try out.appendSlice(allocator, "</title><id>https://mcglynn.dev");
        try markdown.writeEscaped(&out, allocator, post.route);
        try out.appendSlice(allocator, "</id><link href=\"https://mcglynn.dev");
        try markdown.writeEscaped(&out, allocator, post.route);
        try out.appendSlice(allocator, "\"/><updated>");
        try markdown.writeEscaped(&out, allocator, post.date);
        try out.appendSlice(allocator, "T00:00:00Z</updated><summary>");
        try markdown.writeEscaped(&out, allocator, post.summary);
        try out.appendSlice(allocator, "</summary></entry>\n");
    }
    try out.appendSlice(allocator, "</feed>\n");
    return out.toOwnedSlice(allocator);
}

fn writeRoute(allocator: Allocator, io: Io, output_dir: []const u8, route: []const u8, data: []const u8) !void {
    const relative = if (std.mem.eql(u8, route, "/"))
        try allocator.dupe(u8, "index.html")
    else
        try std.fmt.allocPrint(allocator, "{s}.html", .{route[1..]});
    try writeFile(allocator, io, output_dir, relative, data);
}

fn writeFile(allocator: Allocator, io: Io, output_dir: []const u8, relative_path: []const u8, data: []const u8) !void {
    const path = try std.fs.path.join(allocator, &.{ output_dir, relative_path });
    if (std.fs.path.dirname(path)) |parent| try Dir.cwd().createDirPath(io, parent);
    try Dir.cwd().writeFile(io, .{ .sub_path = path, .data = data });
}

fn readPageAsset(
    allocator: Allocator,
    io: Io,
    page: *const Page,
    asset: []const u8,
    limit: usize,
) ![]const u8 {
    const source_parent = std.fs.path.dirname(page.source_path) orelse return error.InvalidPageAsset;
    const source = try std.fs.path.join(allocator, &.{ source_parent, asset });
    return Dir.cwd().readFileAlloc(io, source, allocator, .limited(limit));
}

fn copyStatic(allocator: Allocator, io: Io, output_dir: []const u8) !void {
    const cwd = Dir.cwd();
    var root = try cwd.openDir(io, "static", .{ .iterate = true });
    defer root.close(io);
    var walker = try root.walk(allocator);
    defer walker.deinit();

    while (try walker.next(io)) |entry| {
        if (std.mem.eql(u8, entry.basename, ".DS_Store")) continue;
        const source = try std.fs.path.join(allocator, &.{ "static", entry.path });
        const destination = try std.fs.path.join(allocator, &.{ output_dir, entry.path });
        switch (entry.kind) {
            .directory => try cwd.createDirPath(io, destination),
            .file => try cwd.copyFile(source, cwd, destination, io, .{ .make_path = true }),
            else => {},
        }
    }
}

fn copyRootFile(allocator: Allocator, io: Io, output_dir: []const u8, name: []const u8) !void {
    const destination = try std.fs.path.join(allocator, &.{ output_dir, name });
    try Dir.cwd().copyFile(name, Dir.cwd(), destination, io, .{ .make_path = true });
}

fn copyPageAssets(allocator: Allocator, io: Io, output_dir: []const u8, page: *const Page) !void {
    const source_parent = std.fs.path.dirname(page.source_path) orelse return;
    const cwd = Dir.cwd();
    var dir = try cwd.openDir(io, source_parent, .{ .iterate = true });
    defer dir.close(io);
    var iterator = dir.iterate();

    while (try iterator.next(io)) |entry| {
        if (entry.kind != .file or !shouldCopyPageAsset(entry.name)) continue;

        const source = try std.fs.path.join(allocator, &.{ source_parent, entry.name });
        const destination = if (std.mem.eql(u8, page.route, "/"))
            try std.fs.path.join(allocator, &.{ output_dir, "media", entry.name })
        else
            try std.fmt.allocPrint(allocator, "{s}/media{s}/{s}", .{ output_dir, page.route, entry.name });
        try cwd.copyFile(source, cwd, destination, io, .{ .make_path = true });
    }
}

fn shouldCopyPageAsset(name: []const u8) bool {
    if (name.len == 0 or name[0] == '.') return false;
    const extension = std.fs.path.extension(name);
    return !std.ascii.eqlIgnoreCase(extension, ".md") and
        !std.ascii.eqlIgnoreCase(extension, ".css");
}

test "front matter is flat and routes are explicit" {
    const source =
        \\---
        \\title: Example
        \\route: /docs/example
        \\kind: doc
        \\summary: A small page.
        \\order: 3
        \\---
        \\# Body
    ;
    const page = try parsePage("example.md", source);
    try std.testing.expectEqualStrings("Example", page.title);
    try std.testing.expectEqualStrings("/docs/example", page.route);
    try std.testing.expectEqual(Kind.doc, page.kind);
    try std.testing.expectEqual(@as(u32, 3), page.order);
}

test "front matter rejects unsafe and implicit routes" {
    const source =
        \\---
        \\title: Example
        \\route: //example.com
        \\kind: page
        \\---
        \\Body
    ;
    try std.testing.expectError(error.InvalidRoute, parsePage("example.md", source));
}

test "shell includes copyright footer" {
    const html = try renderShell(
        std.testing.allocator,
        "Example",
        "A small page.",
        "/example",
        "<main>Body</main>",
        false,
        false,
    );
    defer std.testing.allocator.free(html);

    try std.testing.expect(std.mem.indexOf(u8, html, "&copy; 2026 Jeff McGlynn") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "/img/jeff-mcglynn.jpg") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "logo.svg") == null);
}

test "math shell uses self-hosted CSP-compatible assets" {
    const html = try renderShell(
        std.testing.allocator,
        "Math",
        "A technical note with equations.",
        "/docs/math",
        "<main><span class=\"math-inline\">\\(x\\)</span></main>",
        true,
        false,
    );
    defer std.testing.allocator.free(html);

    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/katex/katex.min.css") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/katex/katex.min.js") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/katex/auto-render.min.js") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/katex/math.js") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "cdn.jsdelivr.net") == null);
    try std.testing.expect(std.mem.indexOf(u8, html, " onload=") == null);
}

test "loc chart shell assets are conditional" {
    const html = try renderShell(
        std.testing.allocator,
        "Chart",
        "A bounded chart.",
        "/docs/chart",
        "<main><figure class=\"loc-chart\"></figure></main>",
        false,
        true,
    );
    defer std.testing.allocator.free(html);

    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/loc-chart/loc-chart.css") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/loc-chart/loc-chart.js") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "/vendor/katex/") == null);
}

test "page assets reject hidden files and source files" {
    try std.testing.expect(shouldCopyPageAsset("diagram.svg"));
    try std.testing.expect(shouldCopyPageAsset("capture.PNG"));
    try std.testing.expect(!shouldCopyPageAsset(".DS_Store"));
    try std.testing.expect(!shouldCopyPageAsset(".private-note"));
    try std.testing.expect(!shouldCopyPageAsset("article.md"));
    try std.testing.expect(!shouldCopyPageAsset("theme.CSS"));
}
