---
title: Geode, a Slug-inspired SVG renderer
route: /docs/donner/geode-slug-renderer
kind: doc
summary: Slug's analytic GPU curve rendering, the prior art it contributed, and the WebGPU and SVG engine work Donner adds in Geode.
updated: 2026-07-12
order: 27
---

Geode is Donner's GPU renderer. Its analytic path pipeline is inspired by Eric Lengyel's Slug algorithm, then adapted to WebGPU and to the much broader job of rendering complete SVG documents.

That lineage should be explicit. Donner did not invent Slug. Geode began after Lengyel released public reference shaders and dedicated the Slug patent to the public domain.

## Timeline and terms

- On March 17, 2026, Lengyel published [A Decade of Slug](https://terathon.com/blog/decade-slug.html). The announcement says the patent was permanently dedicated to the public domain and points to newly published reference shaders.
- The [Slug reference repository](https://github.com/EricLengyel/Slug) provides HLSL shaders under MIT and Apache 2.0 license files. Its README also requires credit when the code is used in distributed software.
- Donner's first Geode foundation commit, [`4147d9da3`](https://github.com/jwmcglynn/donner/commit/4147d9da3a5051a112f8009d40dff0bc594c91da), landed on April 8, 2026.
- The WebGPU integration MVP, [`8fc20ac7b`](https://github.com/jwmcglynn/donner/commit/8fc20ac7b6cf2737eb71611cb173e8f058f3608b), followed the same day.

This is an engineering history and attribution statement, not legal advice. The patent dedication, repository license files, and repository credit requirement are distinct facts and should be reviewed directly by anyone reusing the reference code.

## The core Slug idea

Slug renders vector outlines directly from Bezier curve data on the GPU. It avoids pre-rendered glyph textures and does not need to approximate every curve with a dense triangle mesh.

The public reference material describes quadratic Bezier curves stored as control points, plus horizontal and vertical bands that narrow the curves a fragment shader must examine. The shader evaluates ray intersections and winding information to decide coverage robustly.

![Quadratic curve, extrema, and monotonic pieces](geode-quadratic-extrema.svg)

A quadratic curve has two endpoints and one control point. Splitting curves at X and Y extrema produces monotonic pieces. Those pieces can be indexed into bands so a fragment does not test every curve in the outline.

![Horizontal and vertical band decomposition](geode-band-decomposition.svg)

The Slug repository recommends slightly overlapping bands, descending curve order by maximum coordinate, and omission of curves parallel to the test ray because those curves cannot contribute to winding for that direction.

## What Geode adds

Slug's reference shaders solve an important curve-coverage problem. An SVG backend still needs a document engine around that algorithm. Geode adds and integrates:

- a WebGPU implementation and WGSL shaders behind Donner's `RendererInterface`;
- conversion of cubic SVG paths into quadratic segments;
- splitting at extrema and horizontal plus vertical band data for dual-ray coverage;
- one bounding quad, rendered as two triangles, for each analytic path invocation;
- SVG fill rules, strokes, transforms, gradients, patterns, clips, masks, filters, layers, images, markers, and text outlines;
- resource caching and persistent GPU state; and
- direct integration with Donner's native and browser editor canvases.

![A path bounding quad and fragment ray tests](geode-bounding-quad.svg)

The quad is deliberately simple. It limits fragment invocation to the path's bounds while the analytic shader decides which samples are actually inside the outline. Complex SVG semantics are handled around that core through Donner's render driver, paint resolution, offscreen layers, and backend resources.

## Cubics, quadratics, and SVG paths

SVG paths can contain cubic Bezier curves, while the Slug representation is quadratic. Geode therefore converts cubic segments to one or more quadratics within a bounded error, then splits the result where needed for monotonic band indexing.

This is not a generic claim that quadratic conversion is free. More segments mean more curve and band data. Too few segments lose geometric fidelity. The encoder balances those costs before the GPU sees the path.

## Fill and stroke

For fills, the shader determines analytic coverage from the original outline representation and the SVG fill rule. Strokes are expanded into their own outlines, then sent through the same analytic path machinery. That keeps caps, joins, dashes, transforms, and paint order in the SVG engine rather than baking a second unrelated rasterizer into Geode.

## Where Slug ends and Donner begins

![Slug prior art and Donner-specific integration](geode-lineage.svg)

Slug contributes the curve-centered GPU rendering approach, winding calculation, band organization, and published shader reference. Donner contributes a mutable SVG DOM, CSS cascade, SVG geometry and references, backend-neutral snapshots, WebGPU resource management, compositing, conformance testing, and editor behavior.

That boundary is the useful story. Geode is valuable because it connects proven analytic curve ideas to a complete, editable SVG document pipeline.

## Checked implementation state

The Donner-specific claims on this page were checked against public revision [`f60783846`](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67) on July 12, 2026. Exact backend behavior continues to evolve, and the public source and tests remain authoritative.

## Primary sources

- [A Decade of Slug](https://terathon.com/blog/decade-slug.html), Eric Lengyel, March 17, 2026
- [Slug reference shaders and terms](https://github.com/EricLengyel/Slug)
- [GPU-Centered Font Rendering Directly from Glyph Outlines](https://jcgt.org/published/0006/02/02/), Eric Lengyel, 2017
- [Geode path encoder](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/geode/GeodePathEncoder.cc)
- [Geode renderer](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/RendererGeode.cc)
- [Geode shaders](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/geode/shaders)

Return to the [Donner overview](/docs/donner), or read how Donner moves [from SVG elements to render commands](/docs/donner/ecs-render-pipeline).
