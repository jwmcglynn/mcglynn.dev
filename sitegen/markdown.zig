const std = @import("std");

const Allocator = std.mem.Allocator;
const ByteList = std.ArrayList(u8);

pub const RenderError = Allocator.Error || error{UnsafeUrl};

pub const Options = struct {
    asset_base: []const u8 = "",
};

const Footnote = struct {
    label: []const u8,
    text: []const u8,
};

const Context = struct {
    allocator: Allocator,
    out: *ByteList,
    options: Options,
    footnotes: std.ArrayList(Footnote) = .empty,

    fn deinit(self: *Context) void {
        self.footnotes.deinit(self.allocator);
    }
};

pub fn render(allocator: Allocator, input: []const u8, options: Options) RenderError![]u8 {
    var out: ByteList = .empty;
    errdefer out.deinit(allocator);

    var ctx = Context{
        .allocator = allocator,
        .out = &out,
        .options = options,
    };
    defer ctx.deinit();

    var lines: std.ArrayList([]const u8) = .empty;
    defer lines.deinit(allocator);

    var it = std.mem.splitScalar(u8, input, '\n');
    while (it.next()) |raw_line| {
        try lines.append(allocator, std.mem.trimEnd(u8, raw_line, "\r"));
    }

    for (lines.items) |line| {
        if (parseFootnoteDefinition(line)) |note| {
            try ctx.footnotes.append(allocator, note);
        }
    }

    var index: usize = 0;
    while (index < lines.items.len) {
        const line = lines.items[index];
        const trimmed = std.mem.trim(u8, line, " \t");

        if (trimmed.len == 0 or parseFootnoteDefinition(line) != null) {
            index += 1;
            continue;
        }

        if (fenceStart(trimmed)) |fence| {
            try renderCodeBlock(&ctx, lines.items, &index, fence);
            continue;
        }

        if (std.mem.eql(u8, trimmed, "$$")) {
            try renderMathBlock(&ctx, lines.items, &index);
            continue;
        }

        if (heading(line)) |h| {
            try ctx.out.print(allocator, "<h{d} id=\"", .{h.level});
            try writeSlug(&ctx, h.text);
            try ctx.out.appendSlice(allocator, "\">");
            try renderInline(&ctx, h.text, 0);
            try ctx.out.print(allocator, "</h{d}>\n", .{h.level});
            index += 1;
            continue;
        }

        if (isHorizontalRule(trimmed)) {
            try ctx.out.appendSlice(allocator, "<hr>\n");
            index += 1;
            continue;
        }

        if (isTableStart(lines.items, index)) {
            try renderTable(&ctx, lines.items, &index);
            continue;
        }

        if (parseListMarker(line) != null) {
            const marker = parseListMarker(line).?;
            try renderList(&ctx, lines.items, &index, marker.indent, marker.ordered);
            continue;
        }

        if (std.mem.startsWith(u8, trimmed, ">")) {
            try renderBlockquote(&ctx, lines.items, &index);
            continue;
        }

        try renderParagraph(&ctx, lines.items, &index);
    }

    if (ctx.footnotes.items.len > 0) {
        try ctx.out.appendSlice(allocator, "<section class=\"footnotes\" aria-label=\"Footnotes\"><hr><ol>\n");
        for (ctx.footnotes.items) |note| {
            try ctx.out.appendSlice(allocator, "<li id=\"fn-");
            try writeSlug(&ctx, note.label);
            try ctx.out.appendSlice(allocator, "\">");
            try renderInline(&ctx, note.text, 0);
            try ctx.out.appendSlice(allocator, " <a class=\"footnote-backref\" href=\"#fnref-");
            try writeSlug(&ctx, note.label);
            try ctx.out.appendSlice(allocator, "\" aria-label=\"Back to reference\">&#8617;</a></li>\n");
        }
        try ctx.out.appendSlice(allocator, "</ol></section>\n");
    }

    return out.toOwnedSlice(allocator);
}

pub fn writeEscaped(out: *ByteList, allocator: Allocator, text: []const u8) !void {
    for (text) |byte| {
        switch (byte) {
            '&' => try out.appendSlice(allocator, "&amp;"),
            '<' => try out.appendSlice(allocator, "&lt;"),
            '>' => try out.appendSlice(allocator, "&gt;"),
            '"' => try out.appendSlice(allocator, "&quot;"),
            '\'' => try out.appendSlice(allocator, "&#39;"),
            else => try out.append(allocator, byte),
        }
    }
}

const Heading = struct { level: u8, text: []const u8 };

fn heading(line: []const u8) ?Heading {
    var level: u8 = 0;
    while (level < line.len and level < 6 and line[level] == '#') : (level += 1) {}
    if (level == 0 or level >= line.len or line[level] != ' ') return null;
    return .{ .level = level, .text = std.mem.trim(u8, line[level + 1 ..], " \t") };
}

const Fence = struct { char: u8, count: usize, info: []const u8 };

fn fenceStart(line: []const u8) ?Fence {
    if (line.len < 3 or (line[0] != '`' and line[0] != '~')) return null;
    var count: usize = 1;
    while (count < line.len and line[count] == line[0]) : (count += 1) {}
    if (count < 3) return null;
    return .{ .char = line[0], .count = count, .info = std.mem.trim(u8, line[count..], " \t") };
}

fn isFenceClose(line: []const u8, fence: Fence) bool {
    const trimmed = std.mem.trim(u8, line, " \t");
    if (trimmed.len < fence.count) return false;
    for (trimmed) |byte| if (byte != fence.char) return false;
    return true;
}

fn renderCodeBlock(ctx: *Context, lines: []const []const u8, index: *usize, fence: Fence) !void {
    try ctx.out.appendSlice(ctx.allocator, "<pre><code");
    const language = firstWord(fence.info);
    if (language.len > 0 and isSafeClass(language)) {
        try ctx.out.appendSlice(ctx.allocator, " class=\"language-");
        try writeEscaped(ctx.out, ctx.allocator, language);
        try ctx.out.append(ctx.allocator, '"');
    }
    try ctx.out.append(ctx.allocator, '>');

    index.* += 1;
    while (index.* < lines.len and !isFenceClose(lines[index.*], fence)) : (index.* += 1) {
        try writeEscaped(ctx.out, ctx.allocator, lines[index.*]);
        try ctx.out.append(ctx.allocator, '\n');
    }
    if (index.* < lines.len) index.* += 1;
    try ctx.out.appendSlice(ctx.allocator, "</code></pre>\n");
}

fn renderMathBlock(ctx: *Context, lines: []const []const u8, index: *usize) !void {
    try ctx.out.appendSlice(ctx.allocator, "<div class=\"math-display\">\\[\n");
    index.* += 1;
    while (index.* < lines.len and !std.mem.eql(u8, std.mem.trim(u8, lines[index.*], " \t"), "$$")) : (index.* += 1) {
        try writeEscaped(ctx.out, ctx.allocator, lines[index.*]);
        try ctx.out.append(ctx.allocator, '\n');
    }
    if (index.* < lines.len) index.* += 1;
    try ctx.out.appendSlice(ctx.allocator, "\\]</div>\n");
}

fn renderParagraph(ctx: *Context, lines: []const []const u8, index: *usize) !void {
    try ctx.out.appendSlice(ctx.allocator, "<p>");
    var first = true;
    while (index.* < lines.len) {
        const line = lines[index.*];
        const trimmed = std.mem.trim(u8, line, " \t");
        if (trimmed.len == 0 or (!first and isBlockStart(lines, index.*))) break;
        if (!first) try ctx.out.append(ctx.allocator, ' ');
        try renderInline(ctx, trimmed, 0);
        first = false;
        index.* += 1;
    }
    try ctx.out.appendSlice(ctx.allocator, "</p>\n");
}

fn isBlockStart(lines: []const []const u8, index: usize) bool {
    const trimmed = std.mem.trim(u8, lines[index], " \t");
    return trimmed.len == 0 or
        fenceStart(trimmed) != null or
        std.mem.eql(u8, trimmed, "$$") or
        heading(lines[index]) != null or
        isHorizontalRule(trimmed) or
        parseListMarker(lines[index]) != null or
        std.mem.startsWith(u8, trimmed, ">") or
        parseFootnoteDefinition(lines[index]) != null or
        isTableStart(lines, index);
}

fn renderBlockquote(ctx: *Context, lines: []const []const u8, index: *usize) !void {
    try ctx.out.appendSlice(ctx.allocator, "<blockquote><p>");
    var first = true;
    while (index.* < lines.len) : (index.* += 1) {
        const trimmed = std.mem.trim(u8, lines[index.*], " \t");
        if (!std.mem.startsWith(u8, trimmed, ">")) break;
        if (!first) try ctx.out.append(ctx.allocator, ' ');
        try renderInline(ctx, std.mem.trim(u8, trimmed[1..], " \t"), 0);
        first = false;
    }
    try ctx.out.appendSlice(ctx.allocator, "</p></blockquote>\n");
}

const ListMarker = struct {
    indent: usize,
    ordered: bool,
    text: []const u8,
};

fn parseListMarker(line: []const u8) ?ListMarker {
    var indent: usize = 0;
    while (indent < line.len and (line[indent] == ' ' or line[indent] == '\t')) : (indent += 1) {}
    if (indent >= line.len) return null;

    if ((line[indent] == '-' or line[indent] == '*' or line[indent] == '+') and
        indent + 1 < line.len and line[indent + 1] == ' ')
    {
        return .{ .indent = indent, .ordered = false, .text = std.mem.trim(u8, line[indent + 2 ..], " \t") };
    }

    var cursor = indent;
    while (cursor < line.len and std.ascii.isDigit(line[cursor])) : (cursor += 1) {}
    if (cursor > indent and cursor + 1 < line.len and line[cursor] == '.' and line[cursor + 1] == ' ') {
        return .{ .indent = indent, .ordered = true, .text = std.mem.trim(u8, line[cursor + 2 ..], " \t") };
    }
    return null;
}

fn renderList(ctx: *Context, lines: []const []const u8, index: *usize, indent: usize, ordered: bool) !void {
    const tag = if (ordered) "ol" else "ul";
    try ctx.out.print(ctx.allocator, "<{s}>\n", .{tag});

    while (index.* < lines.len) {
        const marker = parseListMarker(lines[index.*]) orelse break;
        if (marker.indent != indent or marker.ordered != ordered) break;

        try ctx.out.appendSlice(ctx.allocator, "<li>");
        try renderInline(ctx, marker.text, 0);
        index.* += 1;

        while (index.* < lines.len) {
            const next_line = lines[index.*];
            if (std.mem.trim(u8, next_line, " \t").len == 0) break;
            if (parseListMarker(next_line)) |nested| {
                if (nested.indent > indent) {
                    try renderList(ctx, lines, index, nested.indent, nested.ordered);
                    continue;
                }
                break;
            }
            const continuation_indent = leadingWhitespace(next_line);
            if (continuation_indent > indent) {
                try ctx.out.append(ctx.allocator, ' ');
                try renderInline(ctx, std.mem.trim(u8, next_line, " \t"), 0);
                index.* += 1;
                continue;
            }
            break;
        }
        try ctx.out.appendSlice(ctx.allocator, "</li>\n");
    }
    try ctx.out.print(ctx.allocator, "</{s}>\n", .{tag});
}

fn leadingWhitespace(line: []const u8) usize {
    var count: usize = 0;
    while (count < line.len and (line[count] == ' ' or line[count] == '\t')) : (count += 1) {}
    return count;
}

fn isTableStart(lines: []const []const u8, index: usize) bool {
    return index + 1 < lines.len and
        std.mem.indexOfScalar(u8, lines[index], '|') != null and
        isTableSeparator(lines[index + 1]);
}

fn isTableSeparator(line: []const u8) bool {
    var cells = std.mem.splitScalar(u8, tableContent(line), '|');
    var count: usize = 0;
    while (cells.next()) |raw_cell| {
        const cell = std.mem.trim(u8, raw_cell, " \t");
        var dashes: usize = 0;
        for (cell) |byte| {
            if (byte == '-') dashes += 1 else if (byte != ':') return false;
        }
        if (dashes < 3) return false;
        count += 1;
    }
    return count > 0;
}

fn renderTable(ctx: *Context, lines: []const []const u8, index: *usize) !void {
    try ctx.out.appendSlice(ctx.allocator, "<div class=\"table-wrap\"><table><thead>");
    try renderTableRow(ctx, lines[index.*], "th");
    try ctx.out.appendSlice(ctx.allocator, "</thead><tbody>\n");
    index.* += 2;
    while (index.* < lines.len) : (index.* += 1) {
        const line = lines[index.*];
        if (std.mem.trim(u8, line, " \t").len == 0 or std.mem.indexOfScalar(u8, line, '|') == null) break;
        try renderTableRow(ctx, line, "td");
    }
    try ctx.out.appendSlice(ctx.allocator, "</tbody></table></div>\n");
}

fn renderTableRow(ctx: *Context, line: []const u8, tag: []const u8) !void {
    try ctx.out.appendSlice(ctx.allocator, "<tr>");
    var cells = std.mem.splitScalar(u8, tableContent(line), '|');
    while (cells.next()) |cell| {
        try ctx.out.print(ctx.allocator, "<{s}>", .{tag});
        try renderInline(ctx, std.mem.trim(u8, cell, " \t"), 0);
        try ctx.out.print(ctx.allocator, "</{s}>", .{tag});
    }
    try ctx.out.appendSlice(ctx.allocator, "</tr>\n");
}

fn tableContent(line: []const u8) []const u8 {
    var content = std.mem.trim(u8, line, " \t");
    if (content.len > 0 and content[0] == '|') content = content[1..];
    if (content.len > 0 and content[content.len - 1] == '|') content = content[0 .. content.len - 1];
    return content;
}

fn parseFootnoteDefinition(line: []const u8) ?Footnote {
    const trimmed = std.mem.trim(u8, line, " \t");
    if (!std.mem.startsWith(u8, trimmed, "[^")) return null;
    const close_rel = std.mem.indexOfScalar(u8, trimmed[2..], ']') orelse return null;
    const close = close_rel + 2;
    if (close + 1 >= trimmed.len or trimmed[close + 1] != ':') return null;
    return .{
        .label = trimmed[2..close],
        .text = std.mem.trim(u8, trimmed[close + 2 ..], " \t"),
    };
}

fn renderInline(ctx: *Context, input: []const u8, depth: u8) RenderError!void {
    if (depth > 8) return writeEscaped(ctx.out, ctx.allocator, input);

    var index: usize = 0;
    while (index < input.len) {
        if (std.mem.startsWith(u8, input[index..], "![")) {
            if (try renderImage(ctx, input, &index)) continue;
        }

        if (std.mem.startsWith(u8, input[index..], "[^")) {
            if (try renderFootnoteReference(ctx, input, &index)) continue;
        }

        if (input[index] == '[') {
            if (try renderLink(ctx, input, &index, depth)) continue;
        }

        if (input[index] == '`') {
            if (findClosing(input, index + 1, "`")) |close| {
                try ctx.out.appendSlice(ctx.allocator, "<code>");
                try writeEscaped(ctx.out, ctx.allocator, input[index + 1 .. close]);
                try ctx.out.appendSlice(ctx.allocator, "</code>");
                index = close + 1;
                continue;
            }
        }

        if (std.mem.startsWith(u8, input[index..], "**")) {
            if (findClosing(input, index + 2, "**")) |close| {
                try ctx.out.appendSlice(ctx.allocator, "<strong>");
                try renderInline(ctx, input[index + 2 .. close], depth + 1);
                try ctx.out.appendSlice(ctx.allocator, "</strong>");
                index = close + 2;
                continue;
            }
        }

        if (std.mem.startsWith(u8, input[index..], "~~")) {
            if (findClosing(input, index + 2, "~~")) |close| {
                try ctx.out.appendSlice(ctx.allocator, "<del>");
                try renderInline(ctx, input[index + 2 .. close], depth + 1);
                try ctx.out.appendSlice(ctx.allocator, "</del>");
                index = close + 2;
                continue;
            }
        }

        if (std.mem.startsWith(u8, input[index..], "$$")) {
            if (findClosing(input, index + 2, "$$")) |close| {
                try ctx.out.appendSlice(ctx.allocator, "<span class=\"math-inline\">\\(");
                try writeEscaped(ctx.out, ctx.allocator, input[index + 2 .. close]);
                try ctx.out.appendSlice(ctx.allocator, "\\)</span>");
                index = close + 2;
                continue;
            }
        }

        if (input[index] == '*' or input[index] == '_') {
            const marker = input[index .. index + 1];
            if (findClosing(input, index + 1, marker)) |close| {
                try ctx.out.appendSlice(ctx.allocator, "<em>");
                try renderInline(ctx, input[index + 1 .. close], depth + 1);
                try ctx.out.appendSlice(ctx.allocator, "</em>");
                index = close + 1;
                continue;
            }
        }

        if (std.mem.startsWith(u8, input[index..], "https://") or std.mem.startsWith(u8, input[index..], "http://")) {
            var end = index;
            while (end < input.len and !std.ascii.isWhitespace(input[end]) and input[end] != '<' and input[end] != ']') : (end += 1) {}
            while (end > index and (input[end - 1] == '.' or input[end - 1] == ',' or input[end - 1] == ';')) end -= 1;
            const url = input[index..end];
            try ctx.out.appendSlice(ctx.allocator, "<a href=\"");
            try writeEscaped(ctx.out, ctx.allocator, url);
            try ctx.out.appendSlice(ctx.allocator, "\">");
            try writeEscaped(ctx.out, ctx.allocator, url);
            try ctx.out.appendSlice(ctx.allocator, "</a>");
            index = end;
            continue;
        }

        const one = input[index .. index + 1];
        try writeEscaped(ctx.out, ctx.allocator, one);
        index += 1;
    }
}

fn renderImage(ctx: *Context, input: []const u8, index: *usize) RenderError!bool {
    const alt_close = findClosing(input, index.* + 2, "]") orelse return false;
    if (alt_close + 1 >= input.len or input[alt_close + 1] != '(') return false;
    const url_close = findClosing(input, alt_close + 2, ")") orelse return false;
    const alt = input[index.* + 2 .. alt_close];
    const url = std.mem.trim(u8, input[alt_close + 2 .. url_close], " \t");
    if (!isSafeUrl(url)) return error.UnsafeUrl;

    try ctx.out.appendSlice(ctx.allocator, "<img src=\"");
    if (isRelativeAsset(url)) {
        if (ctx.options.asset_base.len == 0 or std.mem.eql(u8, ctx.options.asset_base, "/")) {
            try ctx.out.append(ctx.allocator, '/');
        } else {
            try writeEscaped(ctx.out, ctx.allocator, ctx.options.asset_base);
            try ctx.out.append(ctx.allocator, '/');
        }
    }
    try writeEscaped(ctx.out, ctx.allocator, url);
    try ctx.out.appendSlice(ctx.allocator, "\" alt=\"");
    try writeEscaped(ctx.out, ctx.allocator, alt);
    try ctx.out.appendSlice(ctx.allocator, "\">");
    index.* = url_close + 1;
    return true;
}

fn renderLink(ctx: *Context, input: []const u8, index: *usize, depth: u8) RenderError!bool {
    const label_close = findClosing(input, index.* + 1, "]") orelse return false;
    if (label_close + 1 >= input.len or input[label_close + 1] != '(') return false;
    const url_close = findClosing(input, label_close + 2, ")") orelse return false;
    const url = std.mem.trim(u8, input[label_close + 2 .. url_close], " \t");
    if (!isSafeUrl(url)) return error.UnsafeUrl;

    try ctx.out.appendSlice(ctx.allocator, "<a href=\"");
    try writeEscaped(ctx.out, ctx.allocator, url);
    try ctx.out.appendSlice(ctx.allocator, "\">");
    try renderInline(ctx, input[index.* + 1 .. label_close], depth + 1);
    try ctx.out.appendSlice(ctx.allocator, "</a>");
    index.* = url_close + 1;
    return true;
}

fn renderFootnoteReference(ctx: *Context, input: []const u8, index: *usize) RenderError!bool {
    const close = findClosing(input, index.* + 2, "]") orelse return false;
    const label = input[index.* + 2 .. close];
    try ctx.out.appendSlice(ctx.allocator, "<sup class=\"footnote-ref\" id=\"fnref-");
    try writeSlug(ctx, label);
    try ctx.out.appendSlice(ctx.allocator, "\"><a href=\"#fn-");
    try writeSlug(ctx, label);
    try ctx.out.appendSlice(ctx.allocator, "\">");
    try writeEscaped(ctx.out, ctx.allocator, label);
    try ctx.out.appendSlice(ctx.allocator, "</a></sup>");
    index.* = close + 1;
    return true;
}

fn findClosing(input: []const u8, start: usize, needle: []const u8) ?usize {
    if (start > input.len) return null;
    const relative = std.mem.indexOf(u8, input[start..], needle) orelse return null;
    return start + relative;
}

fn writeSlug(ctx: *Context, text: []const u8) !void {
    var wrote = false;
    var separator = false;
    for (text) |byte| {
        if (std.ascii.isAlphanumeric(byte)) {
            if (separator and wrote) try ctx.out.append(ctx.allocator, '-');
            try ctx.out.append(ctx.allocator, std.ascii.toLower(byte));
            wrote = true;
            separator = false;
        } else if (byte == '-' or byte == '_' or std.ascii.isWhitespace(byte)) {
            separator = true;
        }
    }
    if (!wrote) try ctx.out.appendSlice(ctx.allocator, "section");
}

fn isHorizontalRule(line: []const u8) bool {
    if (line.len < 3) return false;
    const marker = line[0];
    if (marker != '-' and marker != '*' and marker != '_') return false;
    for (line) |byte| if (byte != marker and byte != ' ') return false;
    return true;
}

fn firstWord(text: []const u8) []const u8 {
    const trimmed = std.mem.trim(u8, text, " \t");
    const end = std.mem.indexOfAny(u8, trimmed, " \t") orelse trimmed.len;
    return trimmed[0..end];
}

fn isSafeClass(text: []const u8) bool {
    for (text) |byte| {
        if (!std.ascii.isAlphanumeric(byte) and byte != '-' and byte != '_' and byte != '+') return false;
    }
    return true;
}

fn isSafeUrl(url: []const u8) bool {
    if (url.len == 0 or std.mem.indexOfScalar(u8, url, '\n') != null or std.mem.indexOfScalar(u8, url, '\r') != null) return false;
    if (std.mem.startsWith(u8, url, "//")) return false;
    if (url[0] == '/' or url[0] == '#' or std.mem.startsWith(u8, url, "./") or std.mem.startsWith(u8, url, "../")) return true;
    if (std.mem.startsWith(u8, url, "https://") or std.mem.startsWith(u8, url, "http://") or std.mem.startsWith(u8, url, "mailto:")) return true;
    return std.mem.indexOfScalar(u8, url, ':') == null;
}

fn isRelativeAsset(url: []const u8) bool {
    return url.len > 0 and url[0] != '/' and url[0] != '#' and
        !std.mem.startsWith(u8, url, "https://") and
        !std.mem.startsWith(u8, url, "http://") and
        !std.mem.startsWith(u8, url, "mailto:");
}

test "renders the supported block profile" {
    const allocator = std.testing.allocator;
    const source =
        \\# Heading
        \\
        \\A **small** paragraph with [a link](/docs) and `code`.
        \\
        \\- one
        \\  - nested
        \\- two
        \\
        \\| A | B |
        \\| --- | --- |
        \\| 1 | 2 |
        \\
        \\```zig
        \\const answer = 42;
        \\```
    ;
    const html = try render(allocator, source, .{});
    defer allocator.free(html);

    try std.testing.expect(std.mem.indexOf(u8, html, "<h1 id=\"heading\">Heading</h1>") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "<strong>small</strong>") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "<ul>") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "<table>") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "language-zig") != null);
}

test "escapes raw HTML and unsafe URLs" {
    const allocator = std.testing.allocator;
    const escaped = try render(allocator, "<script>alert(1)</script>", .{});
    defer allocator.free(escaped);
    try std.testing.expectEqualStrings("<p>&lt;script&gt;alert(1)&lt;/script&gt;</p>\n", escaped);

    try std.testing.expectError(error.UnsafeUrl, render(allocator, "[bad](javascript:alert)", .{}));
}

test "rewrites relative image assets under the page route" {
    const allocator = std.testing.allocator;
    const html = try render(allocator, "![Diagram](diagram.png)", .{ .asset_base = "/docs/example" });
    defer allocator.free(html);
    try std.testing.expect(std.mem.indexOf(u8, html, "src=\"/docs/example/diagram.png\"") != null);
}

test "preserves an intentionally empty leading table cell" {
    const allocator = std.testing.allocator;
    const source =
        \\| | OpenGL | DirectX |
        \\| --- | --- | --- |
        \\| Handedness | Right | Left |
    ;
    const html = try render(allocator, source, .{});
    defer allocator.free(html);
    try std.testing.expect(std.mem.indexOf(u8, html, "<tr><th></th><th>OpenGL</th><th>DirectX</th></tr>") != null);
}

test "renders inline and display LaTeX delimiters" {
    const allocator = std.testing.allocator;
    const source =
        \\Inline $$\mathbf{v}$$ math.
        \\
        \\$$
        \\\begin{bmatrix}1 & 0 \\ 0 & 1\end{bmatrix}
        \\$$
    ;
    const html = try render(allocator, source, .{});
    defer allocator.free(html);

    try std.testing.expect(std.mem.indexOf(u8, html, "<span class=\"math-inline\">\\(\\mathbf{v}\\)</span>") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "<div class=\"math-display\">\\[") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "\\begin{bmatrix}1 &amp; 0") != null);
    try std.testing.expect(std.mem.indexOf(u8, html, "\\]</div>") != null);
}
