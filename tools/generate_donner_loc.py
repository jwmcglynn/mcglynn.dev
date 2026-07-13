#!/usr/bin/env python3
"""Generate the bounded Donner LoC dataset and static SVG fallback.

Version 1 samples the newest first-parent commit in each UTC calendar month and
counts nonblank lines in tracked text files. It emits no author identity, email,
branch inventory, or commit message.
"""

from __future__ import annotations

import argparse
import csv
import html
from pathlib import Path, PurePosixPath
import subprocess
import sys
from typing import BinaryIO


VERSION = 1
SERIES = ("code", "docs", "other", "tiny_skia_cpp")
COLORS = {
    "code": "#2f9b59",
    "docs": "#b76b1e",
    "other": "#3675ba",
    "tiny_skia_cpp": "#9a4fba",
}
LABELS = {
    "code": "Code",
    "docs": "Documentation",
    "other": "Other project text",
    "tiny_skia_cpp": "tiny-skia-cpp",
}

CODE_EXTENSIONS = {
    ".bzl",
    ".c",
    ".cc",
    ".cpp",
    ".cxx",
    ".h",
    ".hh",
    ".hpp",
    ".hxx",
    ".inc",
    ".js",
    ".m",
    ".metal",
    ".mm",
    ".py",
    ".sh",
    ".ts",
    ".wgsl",
    ".zig",
}
DOC_EXTENSIONS = {".md", ".rst"}
OTHER_EXTENSIONS = {
    ".css",
    ".html",
    ".json",
    ".svg",
    ".toml",
    ".txt",
    ".xml",
    ".yaml",
    ".yml",
}
CODE_NAMES = {"BUILD", "BUILD.bazel", "CMakeLists.txt", "MODULE.bazel", "WORKSPACE", "WORKSPACE.bazel"}
EXCLUDED_PARTS = {
    ".cache",
    ".git",
    ".zig-cache",
    "bazel-bin",
    "bazel-out",
    "bazel-testlogs",
    "build",
    "coverage",
    "dist",
    "external",
    "node_modules",
    "reports",
    "vendor",
    "zig-out",
}


def git(repo: Path, *args: str, text: bool = True) -> str | bytes:
    result = subprocess.run(
        ["git", "-C", str(repo), *args],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
        text=text,
    )
    return result.stdout


def classify(path_text: str) -> str | None:
    path = PurePosixPath(path_text)
    parts = path.parts
    if parts[:2] == ("third_party", "tiny-skia-cpp"):
        return "tiny_skia_cpp"
    if "third_party" in parts or any(part in EXCLUDED_PARTS for part in parts):
        return None
    if path.name in CODE_NAMES or path.suffix.lower() in CODE_EXTENSIONS:
        return "code"
    if path.suffix.lower() in DOC_EXTENSIONS or path.name in {"LICENSE", "README"}:
        return "docs"
    if path.suffix.lower() in OTHER_EXTENSIONS:
        return "other"
    return None


def monthly_samples(repo: Path, ref: str) -> list[tuple[str, str]]:
    log = str(git(repo, "log", "--first-parent", "--reverse", "--format=%H%x09%cs", ref))
    by_month: dict[str, tuple[str, str]] = {}
    for line in log.splitlines():
        revision, date = line.split("\t", 1)
        by_month[date[:7]] = (revision, date)
    samples = list(by_month.values())
    if len(samples) < 2:
        raise ValueError("expected at least two monthly first-parent samples")
    return samples


class BlobReader:
    def __init__(self, repo: Path) -> None:
        self.process = subprocess.Popen(
            ["git", "-C", str(repo), "cat-file", "--batch"],
            stdin=subprocess.PIPE,
            stdout=subprocess.PIPE,
            stderr=subprocess.PIPE,
        )
        if self.process.stdin is None or self.process.stdout is None:
            raise RuntimeError("failed to start git cat-file")
        self.stdin: BinaryIO = self.process.stdin
        self.stdout: BinaryIO = self.process.stdout

    def read(self, object_id: str) -> bytes:
        self.stdin.write(object_id.encode("ascii") + b"\n")
        self.stdin.flush()
        header = self.stdout.readline().decode("ascii").strip().split()
        if len(header) != 3 or header[1] != "blob":
            raise RuntimeError(f"unexpected git cat-file response for {object_id}: {header}")
        size = int(header[2])
        data = self.stdout.read(size)
        if self.stdout.read(1) != b"\n":
            raise RuntimeError("git cat-file framing error")
        return data

    def close(self) -> None:
        self.stdin.close()
        self.process.wait(timeout=10)
        if self.process.returncode != 0:
            error = self.process.stderr.read().decode("utf-8", errors="replace") if self.process.stderr else ""
            raise RuntimeError(error or "git cat-file failed")


def tree_entries(repo: Path, revision: str) -> list[tuple[str, str, str]]:
    raw = bytes(git(repo, "ls-tree", "-r", "-z", revision, text=False))
    entries: list[tuple[str, str, str]] = []
    for record in raw.split(b"\0"):
        if not record:
            continue
        metadata, path = record.split(b"\t", 1)
        _mode, kind, object_id = metadata.decode("ascii").split()
        entries.append((kind, object_id, path.decode("utf-8", errors="strict")))
    return entries


def count_nonblank(data: bytes) -> int:
    if b"\0" in data:
        return 0
    return sum(1 for line in data.splitlines() if line.strip())


def collect(repo: Path, samples: list[tuple[str, str]]) -> list[dict[str, int | str]]:
    cache: dict[str, int] = {}
    reader = BlobReader(repo)
    rows: list[dict[str, int | str]] = []
    try:
        for revision, date in samples:
            totals = {series: 0 for series in SERIES}
            for kind, object_id, path in tree_entries(repo, revision):
                category = classify(path)
                if kind != "blob" or category is None:
                    continue
                if object_id not in cache:
                    cache[object_id] = count_nonblank(reader.read(object_id))
                totals[category] += cache[object_id]
            rows.append({"date": date, **totals})
            print(f"sampled {date} {revision[:12]}", file=sys.stderr)
    finally:
        reader.close()
    return rows


def write_csv(path: Path, rows: list[dict[str, int | str]], samples: list[tuple[str, str]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8", newline="") as output:
        output.write(f"# generator: tools/generate_donner_loc.py v{VERSION}\n")
        output.write(f"# source: public Donner first-parent {samples[0][0]}..{samples[-1][0]}\n")
        output.write("# cadence: newest first-parent commit in each UTC calendar month\n")
        output.write("# metric: nonblank lines in tracked classified text files\n")
        output.write("# exclusions: generated output, build trees, caches, reports, dependency mirrors, and unclassified files\n")
        writer = csv.DictWriter(output, fieldnames=("date", *SERIES), lineterminator="\n")
        writer.writeheader()
        writer.writerows(rows)


def write_svg(path: Path, rows: list[dict[str, int | str]]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    width, height = 1000, 560
    left, right, top, bottom = 92, 960, 55, 430
    maximum = max(int(row[series]) for row in rows for series in SERIES) or 1

    def x_at(index: int) -> float:
        return left + (right - left) * index / (len(rows) - 1)

    def y_at(value: int) -> float:
        return bottom - (bottom - top) * value / maximum

    lines = [
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 560" role="img" aria-labelledby="title desc">',
        '  <title id="title">Donner tracked nonblank lines by category</title>',
        '  <desc id="desc">A monthly line chart separates code, documentation, other project text, and the tiny-skia-cpp port. Exact values are available in the adjacent table.</desc>',
        '  <rect width="1000" height="560" rx="24" fill="#101612"/>',
    ]
    for step in range(5):
        y = bottom - (bottom - top) * step / 4
        value = round(maximum * step / 4)
        lines.append(f'  <line x1="{left}" x2="{right}" y1="{y:.2f}" y2="{y:.2f}" stroke="#33423a"/>')
        lines.append(f'  <text x="{left - 14}" y="{y + 9:.2f}" text-anchor="end" fill="#9aa9a0" font-family="system-ui,sans-serif" font-size="28">{value:,}</text>')
    for series in SERIES:
        points = " ".join(f"{x_at(index):.2f},{y_at(int(row[series])):.2f}" for index, row in enumerate(rows))
        lines.append(f'  <polyline points="{points}" fill="none" stroke="{COLORS[series]}" stroke-width="5" stroke-linecap="round" stroke-linejoin="round"/>')
    lines.append(f'  <text x="{left}" y="480" fill="#9aa9a0" font-family="system-ui,sans-serif" font-size="26">{html.escape(str(rows[0]["date"]))}</text>')
    lines.append(f'  <text x="{right}" y="480" text-anchor="end" fill="#9aa9a0" font-family="system-ui,sans-serif" font-size="26">{html.escape(str(rows[-1]["date"]))}</text>')
    legend_x = (130, 330, 575, 795)
    for x, series in zip(legend_x, SERIES, strict=True):
        lines.append(f'  <line x1="{x}" x2="{x + 30}" y1="520" y2="520" stroke="{COLORS[series]}" stroke-width="6"/>')
        lines.append(f'  <text x="{x + 40}" y="528" fill="#dce6df" font-family="system-ui,sans-serif" font-size="22">{html.escape(LABELS[series])}</text>')
    lines.append("</svg>\n")
    path.write_text("\n".join(lines), encoding="utf-8")


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--repo", required=True, type=Path, help="Public Donner Git checkout")
    parser.add_argument("--ref", required=True, help="Public source revision")
    parser.add_argument("--csv", required=True, type=Path, help="Output CSV path")
    parser.add_argument("--svg", required=True, type=Path, help="Output static SVG path")
    return parser.parse_args()


def main() -> int:
    args = parse_args()
    repo = args.repo.resolve()
    revision = str(git(repo, "rev-parse", "--verify", f"{args.ref}^{{commit}}")).strip()
    samples = monthly_samples(repo, revision)
    rows = collect(repo, samples)
    write_csv(args.csv, rows, samples)
    write_svg(args.svg, rows)
    print(f"wrote {len(rows)} monthly samples through {revision}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
