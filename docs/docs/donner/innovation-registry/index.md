---
title: Donner's engineering innovation registry
route: /docs/donner/innovation-registry
kind: doc
summary: Eight evidence-backed engineering techniques, with public origins, prior art, current status, and limitations.
updated: 2026-07-12
order: 29
---

This is a maintenance registry, not a patent or first-in-industry claim. "Innovation" here means a technique that materially shapes how Donner is built, tested, or used. Some entries are Donner-specific combinations. Others adapt established prior art and say so directly.

The first edition was checked against public Donner revision [`f60783846`](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67) on July 12, 2026. Recheck an entry when its linked source, design, or status changes.

## Registry

| Item | Category | First public anchor | Status | Donner-specific contribution |
| --- | --- | --- | --- | --- |
| [Build feature tiers](#build-feature-tiers) | Build and packaging | [`0c5402b1`](https://github.com/jwmcglynn/donner/commit/0c5402b1db6d9deff5c77c40136ae4e1631992c4) | Active | Optional text and renderer capabilities stay visible in targets and test variants. |
| [Bazel-to-CMake release mirror](#bazel-to-cmake-release-mirror) | Build and packaging | [`b78ad19f`](https://github.com/jwmcglynn/donner/commit/b78ad19f7af502a6fe20269f7ddd65667a3737e0) | Active | Bazel remains authoritative while a checked generator produces consumer-facing CMake metadata. |
| [Grammar fuzzing with durable diagnostics](#grammar-fuzzing-with-durable-diagnostics) | Correctness and diagnostics | [`b26b3ff6`](https://github.com/jwmcglynn/donner/commit/b26b3ff6fad80a052de22f256725b7c8e1b7b400) | Active | Many small SVG and CSS grammars expose structured parsers to libFuzzer and preserve minimized regressions. |
| [Layered visual conformance](#layered-visual-conformance) | Correctness and rendering | [`4fb30290`](https://github.com/jwmcglynn/donner/commit/4fb30290f635ca16c2ce45fa1876f97fa60c7090) | Active | ASCII, focused pixels, backend comparison, and the resvg suite provide different failure resolutions. |
| [C++20 tiny-skia port](#c20-tiny-skia-port) | Rendering and packaging | [`ac8b5f5b`](https://github.com/jwmcglynn/donner/commit/ac8b5f5ba402d8f16dc77d955e1f9216ced67311) | Active | The Rust rasterizer design is ported into a C++-native backend with Donner build and SIMD integration. |
| [Backend-neutral immutable snapshots](#backend-neutral-immutable-snapshots) | Rendering architecture | [`42068563`](https://github.com/jwmcglynn/donner/commit/420685639ccaf88dcb92481ea47e21b35b2cb188), [`a7bb7043`](https://github.com/jwmcglynn/donner/commit/a7bb704367817ffefc26af3f1afd609475be0b75) | Active | SVG traversal records snapshot-owned commands that can replay into tiny-skia or Geode without the live registry. |
| [ECS-backed DOM facade](#ecs-backed-dom-facade) | DOM and ECS | [`8ef5c4a7`](https://github.com/jwmcglynn/donner/commit/8ef5c4a7ba715eb32d995f9776e988ee27104d00) | Active | Public DOM-style handles hide entity and component layout while retaining mutable document behavior. |
| [DOM-first structured source editing](#dom-first-structured-source-editing) | Parsing and editor | [`43e0b991`](https://github.com/jwmcglynn/donner/commit/43e0b9913804b3433c80224c1a10481ac263eb55) | Experimental | Editor gestures become semantic document edits, preserve source where possible, and verify the rendered replay. |

## Build feature tiers

**Problem.** A full SVG stack can pull in text shaping, font decoding, software rendering, WebGPU, and editor dependencies that many library consumers do not need.

**Approach.** Donner uses explicit Bazel build settings and configurations for the simple text path, `text-full`, tiny-skia, and Geode. Renderer-sensitive tests declare the variants they need instead of relying on an invisible machine-wide mode.

**Prior art.** Bazel build settings, `select()`, configuration transitions, and feature matrices are established build-system tools. Donner's contribution is the particular module boundary and the rule that optional features remain testable as named variants.

**Evidence.** See the [build configurations](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/.bazelrc), [building guide](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/building.md), and [CI hardening design](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/design_docs/0031-ci_hardening_2026q2.md).

**Limitation.** More configurations multiply compatibility and CI cost. A target that forgets its compatibility guard can accidentally resolve an optional dependency in a minimal build.

## Bazel-to-CMake release mirror

**Problem.** Donner develops under Bazel, while many C++ consumers expect ordinary CMake packages and targets.

**Approach.** A checked-in generator derives CMake target structure and external dependency mappings from an explicit model. Tests compare generated structure and consumer examples exercise the package path.

**Prior art.** Generated build files and multi-build-system releases are common. Donner does not claim to have invented CMake generation. The project-specific decision is to keep one development graph authoritative and treat the CMake surface as reviewed release output.

**Evidence.** See [`gen_cmakelists.py`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/tools/cmake/gen_cmakelists.py), its [tests](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/tools/cmake/gen_cmakelists_test.py), and the [CMake consumer example](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67/examples/cmake_consumer).

**Limitation.** The mirror can drift when new Bazel patterns exceed the generator's model. Generation tests and a real consumer build remain required release gates.

## Grammar fuzzing with durable diagnostics

**Problem.** SVG combines XML, CSS, path data, transforms, colors, timing, URLs, fonts, compression, and many small numeric grammars. Handwritten happy-path tests miss combinations and malformed inputs.

**Approach.** Donner exposes focused libFuzzer targets at grammar boundaries, retains structured diagnostics, minimizes crashes, and promotes found failures into regression coverage.

**Prior art.** Coverage-guided fuzzing and parser-specific harnesses are established practice. Donner's contribution is broad application across the SVG stack and the use of small typed parsers whose failures remain diagnosable.

**Evidence.** The current tree contains the [fuzzing guide](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/fuzzing.md), [SVG parser fuzzer](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/parser/tests/SVGParser_fuzzer.cc), and focused fuzzers throughout base, XML, CSS, SVG, resources, and editor code.

**Limitation.** A fuzzer proves neither semantic correctness nor complete state-space coverage. Corpus quality, sanitizer coverage, and regression promotion determine how much value it provides.

## Layered visual conformance

**Problem.** Rendering bugs range from one wrong computed property to a few antialiased pixels to a missing full-page effect. One oracle cannot explain all three efficiently.

**Approach.** Donner layers compact ASCII expectations, focused pixel comparisons, cross-backend checks, and the public resvg test suite. Exact checks are preferred where the representation is deterministic; reviewed budgets are used only where rasterization varies.

**Prior art.** Golden-image testing, pixelmatch-style comparison, and resvg's public conformance corpus all predate Donner's adapters. Donner-specific work connects those layers to its feature tiers and renderer backends.

**Evidence.** See the [resvg runner](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/tests/resvg_test_suite.cc), [suite notes](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/tests/README_resvg_test_suite.md), and [conformance design](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/design_docs/0026-svg_conformance_testing.md).

**Limitation.** A generous pixel budget can hide a real regression, while a platform-specific raster difference can create noise. Every exception needs a causal explanation and bounded scope.

## C++20 tiny-skia port

**Problem.** Donner needed a compact, portable software rasterizer without making a large graphics framework mandatory for library and WebAssembly users.

**Approach.** `tiny-skia-cpp` ports the Rust tiny-skia design into idiomatic C++20, then integrates it as Donner's default software backend with CMake, Bazel, ARM NEON, x86, and WebAssembly SIMD paths.

**Prior art.** The algorithms and architecture come from [tiny-skia](https://github.com/RazrFalcon/tiny-skia) and its dependencies. The registry credits that origin. Donner's work is the C++ port, validation, integration, and target-specific optimization.

**Evidence.** See the [ported tree](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67/third_party/tiny-skia-cpp), [bootstrap design](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/third_party/tiny-skia-cpp/docs/design_docs/tiny_skia_cpp_bootstrap.md), and [validation design](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/third_party/tiny-skia-cpp/docs/design_docs/tiny_skia_cpp_validation.md).

**Limitation.** A port creates an ongoing parity and maintenance obligation. Platform SIMD paths, numerical behavior, and upstream fixes must be checked independently.

## Backend-neutral immutable snapshots

**Problem.** A mutable SVG document should not expose backend details or let asynchronous replay dereference state that has already changed.

**Approach.** `RendererDriver` emits backend-neutral operations. `RenderSnapshotRecorder` stores those operations and snapshot-owned resources in an immutable `RenderSnapshot`, tagged with its source revision. Replay targets a concrete `RendererInterface` without consulting the live ECS registry.

**Prior art.** Display lists, command buffers, retained scene snapshots, and interface-driven backends are established graphics patterns. Donner's contribution is applying them at the resolved SVG semantic boundary and enforcing live-registry independence.

**Evidence.** See the [renderer interface design](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/design_docs/0003-renderer_interface_design.md), [`RenderSnapshot`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/RenderSnapshot.h), and [snapshot tests](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/tests/RendererSnapshot_tests.cc).

**Limitation.** Snapshot capture can still need a selected backend as an offscreen factory for filters, masks, and sub-documents. The command stream is backend-neutral; not every preparation step is backend-free.

## ECS-backed DOM facade

**Problem.** SVG needs mutable DOM-like identity and traversal, while rendering benefits from data-oriented computed state and systems.

**Approach.** Public types such as `SVGDocument` and `SVGElement` are stable handles over document-owned entities. Components hold authored and derived state, while systems compute style, geometry, references, and rendering instances.

**Prior art.** DOM APIs and entity-component systems both predate Donner. EnTT supplies the ECS foundation. Donner's contribution is the facade and lifetime contract that keeps entity layout private while supporting detached-node editing and reinsertion.

**Evidence.** See the [ECS architecture](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/ecs.md), [`SVGElement`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/SVGElement.h), and the deeper [render-pipeline note](/docs/donner/ecs-render-pipeline).

**Limitation.** The facade must prevent internal component assumptions from leaking into consumers. Cross-thread mutation and document lifetime require explicit coordination.

## DOM-first structured source editing

**Problem.** An SVG editor has to reconcile semantic object manipulation with source text that users expect to remain understandable and stable.

**Approach.** Editor actions express semantic intent against the document model, preserve source ranges and formatting when possible, then replay and verify the resulting document. Source and canvas remain two views of one document rather than competing authorities.

**Prior art.** Refactoring tools, concrete syntax trees, incremental parsers, and structured editors all explore syntax-preserving semantic edits. Donner's contribution is the SVG-specific combination with ECS identity, renderer replay, undo, and editor interaction tests.

**Evidence.** See the [structured source editing guide](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/structured_source_editing.md), [structured text design](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/design_docs/0049-structured_text_editing.md), and [`SourceEditIntent`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/editor/SourceEditIntent.h).

**Limitation.** Some transformations cannot preserve the user's exact formatting. The system needs explicit fallback behavior, stable selection mapping, and tests that distinguish a semantic edit from an unnecessary whole-document rewrite.

## Maintenance rule

An entry is removed or marked superseded when the linked mechanism no longer exists at the checked revision. Additions need a public source anchor, prior-art context, current status, and a limitation. A list item without those four parts is a candidate, not a registry entry.

Return to the [Donner overview](/docs/donner), examine the [render pipeline](/docs/donner/ecs-render-pipeline), or read about the [development curve](/docs/donner/ai-acceleration).
