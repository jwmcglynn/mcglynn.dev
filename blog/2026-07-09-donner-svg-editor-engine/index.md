---
title: Donner SVG Engine & Editor
route: /2026/07/09/donner-svg-editor-engine
kind: post
date: 2026-07-09
summary: Why I am building Donner as both an embeddable browser-grade SVG2 engine in C++20 and a native SVG editor built on it.
---

[Donner](https://github.com/jwmcglynn/donner) is my long-running personal graphics project: an embeddable SVG2 and CSS3 engine written from scratch in C++20, paired with a native SVG editor built on top of it.

![Donner SVG Engine & Editor splash](donner_splash.svg)

The engine and editor are the same project on purpose. The engine needs a demanding application that exercises parsing, styling, text, rendering, mutation, selection, and diagnostics together. The editor needs a document model that can be inspected and changed without flattening the file into pixels.

## The document is the source format

Many graphics tools use a private authoring format and export SVG at the end. Donner keeps SVG as the document throughout the workflow. A shape remains an SVG element, styles remain CSS, and the in-memory document remains available through a DOM-style API.

![The Donner editor showing SVG source, the rendered canvas, layers, and Inspector](donner-editor-source-canvas.jpg)

*The browser editor keeps the SVG source, rendered canvas, layer tree, and Inspector in one workspace.*

That choice makes interoperability the default rather than an export feature. It also raises the engineering bar: editing has to preserve meaningful structure, and the renderer has to handle the parts of SVG that real documents use.

![SVG source, DOM, and canvas round-trip through the same document](svg-document-loop.svg)

The editor currently includes selection and transform tools with oriented bounding boxes, a pen tool, layers, rich text with real font support, and a built-in XML view with two-way synchronization. Even the editor's icons and cursors are SVG rendered by Donner.

## A browser-grade engine without a browser

Donner's public API is organized around documents, elements, styles, resources, and rendering. Under that surface, the work breaks down into a few large systems:

- Layered XML, SVG, CSS, and value parsers with location-aware diagnostics.
- CSS cascading, inheritance, SVG presentation attributes, and computed style.
- Geometry and layout for paths, shapes, viewports, transforms, text, markers, masks, patterns, and filters.
- An inspectable and mutable SVG DOM-style API.
- A rendering pipeline that captures document state and feeds interchangeable backends.

The default embeddable backend uses [tiny-skia](https://github.com/RazrFalcon/tiny-skia) through a C++ integration for a compact software renderer. Donner's Geode backend targets WebGPU for the editor and GPU-hosted applications. Both sit behind the same renderer facade, so document semantics do not depend on one graphics API.

Geode uses a Slug-based analytic GPU pipeline. Its CPU encoder converts cubic Bezier curves to quadratics, splits them into X- and Y-monotonic segments, and bins the results into horizontal and vertical bands. The GPU draws one bounding quad per path, exactly two triangles, then the fragment shader uses both band sets to evaluate winding and curve coverage. The triangles bound the work; they do not flatten the path into a polygon mesh.

![Geode path encoding from curves to bands and a two-triangle analytic coverage quad](geode-geometry-pipeline.svg)

*The overlaid triangles launch fragments across the path bounds. Horizontal and vertical ray tests recover the curved fill analytically.*

## Correctness has to be measured visually

SVG correctness is not captured by parser tests alone. A document can parse successfully and still render the wrong pixels because of cascading, transforms, clipping, text layout, filter regions, or compositing.

![Visual regression testing compares a reference, Donner render, and highlighted pixel difference](visual-regression-loop.svg)

Donner combines focused unit tests with image comparisons and the [resvg test suite](https://github.com/RazrFalcon/resvg-test-suite). Golden-image regression catches differences across broad SVG behavior, while smaller ASCII-art render tests make local geometry failures readable in a normal test log.

Conformance work is one reason I wanted a complete engine rather than a thin wrapper. When a filter or layout case is wrong, I can trace it from source text through computed document state to the final draw command.

## Untrusted input changes the design

An SVG engine is an input-processing system. XML, CSS, paths, transforms, fonts, filters, and references all expose parsers and resource limits, so security cannot be added only at the renderer boundary.

![Untrusted SVG passes through bounded parsing, document validation, and rendering controls](untrusted-svg-defense.svg)

Donner treats input as untrusted. The public repository currently has 24 fuzzers spanning parser, style, and text paths, plus code coverage and regression corpora for previously fixed cases. The C++ API avoids exceptions and RTTI, favors explicit parse results, and is designed to embed without forcing a host application into a particular runtime model.

Fuzzing does not prove an engine safe, but it continuously tests the exact byte-oriented boundaries most likely to fail under malformed input. Combined with bounded resource behavior, precise diagnostics, and visual regression, it turns security and correctness into everyday engineering work.

## Why build the editor now

An engine can look complete while avoiding the awkward workflows that expose its weakest APIs. An editor cannot. Dragging a transformed object, editing text, changing layer order, switching between visual and XML views, or keeping selection stable across a document mutation forces the engine to behave like a coherent system.

![The Donner pen tool creating a path while source and Inspector update](donner-editor-path-authoring.jpg)

*A path authored on the canvas appears in the SVG source and Inspector without changing formats.*

That pressure runs both ways. Engine conformance gives the editor a trustworthy document model. Editor interaction gives the engine realistic mutation and frame-to-frame workloads. The result should be useful both as a library inside another C++ application and as a creative tool.

![The engine and editor form a feedback loop across commands, the SVG DOM, rendering, and interaction](editor-engine-feedback.svg)

## Try it

The project is under active development, but the current editor is available as a [browser demo](https://jwmcglynn.github.io/donner-editor/). The [GitHub repository](https://github.com/jwmcglynn/donner) contains the C++20 source, build instructions, examples, CLI renderer, test infrastructure, and design documentation. Generated [engine documentation](https://jwmcglynn.github.io/donner/) covers the SVG DOM and embedding APIs.

![Donner can be used through the browser editor, embedded C++ API, or command-line renderer](donner-ways-in.svg)

My goal is not merely to turn SVG files into PNGs. I want Donner to become a serious SVG-native engine and authoring environment where the same structured asset can be embedded, inspected, animated, optimized, and edited without a lossy handoff between tools.
