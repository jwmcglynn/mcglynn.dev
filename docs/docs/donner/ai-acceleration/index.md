---
title: How AI changed Donner's development curve
route: /docs/donner/ai-acceleration
kind: doc
summary: A reproducible project-growth chart and a first-person account of the engineering loop behind Donner's 2026 acceleration.
updated: 2026-07-12
order: 28
---

Donner's public history changes shape in 2026. The engine grows from a long-running SVG library into a project with a second renderer, a native and browser editor, structured editing, a C++20 tiny-skia port, deeper conformance coverage, and much more public design documentation.

AI assistance was part of that acceleration, but "an AI wrote it" is the wrong explanation. The productive unit was a tighter engineering loop: write down the design, split work into bounded changes, demand tests and visual evidence, review the result, preserve what was learned, and keep a human responsible for product and release decisions.

This is a first-person project account paired with public repository measurements. The chart can show when tracked text grew. It cannot prove why, measure quality, assign authorship, or isolate AI as a cause.

## The public curve

```loc-chart
data: donner-loc.csv
fallback: donner-loc-static.svg
title: Donner tracked nonblank lines by category
series: code,docs,other,tiny-skia-cpp
```

The monthly samples show three distinct facts:

- Donner had years of development before the 2026 expansion.
- The in-tree `tiny-skia-cpp` port is large enough to distort the project curve, so it remains a separate, toggleable series.
- First-party code and public documentation also grew sharply. At the pinned July 12 revision, the dataset counts 339,293 nonblank code lines, 39,501 documentation lines, 19,381 other classified project-text lines, and 74,431 lines under `third_party/tiny-skia-cpp`.

No "AI started here" marker appears on the chart. A commit history does not establish a single workflow boundary, and an attractive vertical line would imply more causal precision than the evidence supports.

## What changed in the workflow

### Design became an executable constraint

Public design documents made architecture, non-goals, security boundaries, failure behavior, and verification criteria reviewable before a large implementation landed. That gave AI-assisted work a narrower target and gave reviewers something stronger than a plausible-looking diff to compare against.

The important effect was not document volume. It was reducing ambiguity before code generation and preserving decisions after the immediate conversation ended.

### Tasks became bounded and falsifiable

Large goals were split into changes with an observable result: a parser accepts one grammar, a renderer matches one reference, an editor gesture produces one document mutation, or a build works through one supported path. A bounded task can be rejected cleanly when its evidence does not match its claim.

This matters because fast implementation amplifies both good and bad assumptions. Smaller packets limit the blast radius and make review proportional to risk.

### Tests and images became the feedback language

Donner already used unit and fuzz tests. The accelerated loop leaned harder on multiple independent oracles:

- parser and DOM tests for structure and diagnostics;
- ASCII renderer tests for compact semantic expectations;
- pixel comparison and the resvg suite for visual behavior;
- backend comparison for tiny-skia and Geode; and
- interactive editor checks for source, canvas, and command behavior.

Visual work needs visual evidence. A renderer patch that compiles and returns success can still paint the wrong pixels. A UI patch can satisfy a DOM assertion and still be unusable at 390 pixels wide.

### Review remained a separate operation

AI assistance makes it cheap to produce a coherent explanation for an incorrect change. Review therefore has to inspect the exact diff and the exact evidence, not the confidence of the summary.

For Donner, review asks whether the change fixes the causal layer, preserves public API boundaries, avoids weakening tests, works across enabled build flavors, and matches the claimed rendering result. Operator judgment still decides ambiguous product tradeoffs, release scope, and whether a surprising result is actually desirable.

### Durable public artifacts compounded

Tests, architecture notes, design documents, stable command interfaces, and reproducible examples make later work cheaper. Each artifact gives both people and tools a better starting point. The compounding effect is more important than any single generated patch.

## Stronger evidence than line count

The same public history contains milestones that say more than the chart alone:

- [`42068563`](https://github.com/jwmcglynn/donner/commit/420685639ccaf88dcb92481ea47e21b35b2cb188) introduced the backend-neutral renderer interface on April 2, 2026.
- [`4147d9da`](https://github.com/jwmcglynn/donner/commit/4147d9da3a5051a112f8009d40dff0bc594c91da) established Geode's analytic path foundation on April 8.
- [`200896e5`](https://github.com/jwmcglynn/donner/commit/200896e52ce79476792bb6ab28928d48b55978da) landed the first Donner editor package skeleton on April 10.
- [`abc197fe`](https://github.com/jwmcglynn/donner/commit/abc197fe817e1a6d08df8e9b7416a48ac72cd240) integrated the in-tree editor milestones on April 13.
- [`3fcfccbb`](https://github.com/jwmcglynn/donner/commit/3fcfccbb640abb4230f54c3c57b7187a00104503) connected Geode to the native and WebAssembly editor path on April 19.
- Public tests and design notes expanded alongside those features rather than appearing only after implementation.

These are capability and architecture signals. They still do not produce a scientific estimate of AI's contribution, but they show that the growth was not only duplicated or generated text.

## Reproducing the dataset

The checked-in generator is `tools/generate_donner_loc.py` version 1. Run it against a public Donner checkout and the pinned revision:

```sh
python3 tools/generate_donner_loc.py \
  --repo ../donner \
  --ref f60783846dfe0e205bd544879c869d8b8b0e1a67 \
  --csv docs/docs/donner/ai-acceleration/donner-loc.csv \
  --svg docs/docs/donner/ai-acceleration/donner-loc-static.svg
```

The method is intentionally simple and inspectable:

- walk first-parent history and keep the newest commit in each UTC calendar month;
- count nonblank lines in tracked files with an explicit extension and filename classification;
- separate code, documentation, other project text, and `third_party/tiny-skia-cpp`;
- exclude build output, caches, reports, dependency mirrors, vendored trees other than the independently displayed tiny-skia port, binary files, and unclassified files; and
- emit only sample dates and category totals, with no author names, email addresses, commit messages, or private history.

The CSV records its generator version, source revision range, cadence, metric, and exclusions. Regeneration also produces the static SVG fallback. The interactive chart reads the already-rendered table and makes no network request.

## What the chart does not say

Lines of code are a project-size and activity proxy. They do not measure correctness, usefulness, maintainability, individual productivity, or ownership. Deleting code can be progress. A port can add many lines while changing little user-visible behavior. A small architectural change can matter more than a large feature packet.

The practical conclusion is narrower: with an evidence-heavy engineering loop, AI assistance helped increase the rate at which Donner could explore, implement, test, review, and document public capabilities. The repository remains a human-directed engineering project, and its tests, designs, and released behavior are better evidence than the size curve by itself.

Read the [Donner overview](/docs/donner), follow a path [from SVG elements to render commands](/docs/donner/ecs-render-pipeline), or explore [Geode's Slug-inspired renderer](/docs/donner/geode-slug-renderer).
