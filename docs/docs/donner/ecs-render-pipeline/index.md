---
title: From SVG elements to render commands
route: /docs/donner/ecs-render-pipeline
kind: doc
summary: How Donner turns a public SVG element handle into computed ECS state, an immutable command stream, and backend drawing operations.
updated: 2026-07-12
order: 26
---

Donner presents a DOM-style C++ API, but it prepares and renders documents through an internal entity-component-system. This note follows one `<path>` across that boundary and into a rendering backend.

The implementation details and links here were checked against public Donner revision [`f60783846`](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67) on July 12, 2026.

## The boundary first

`SVGDocument`, `SVGElement`, and concrete types such as `SVGPathElement` are the supported integration surface. A public element handle refers to an internal entity, but callers should not build features around component layout or system ordering. Those details can change while the facade remains stable.

![Public DOM facade over Donner's private ECS](ecs-dom-boundary.svg)

The distinction matters for lifetime as well as API design. Public handles can keep detached nodes alive so a caller can remove, inspect, edit, and reinsert an element. The registry and its systems remain document-owned implementation machinery.

## One path through the engine

Consider this document:

```svg
<svg viewBox="0 0 64 64">
  <path class="mark" d="M8 52 Q32 4 56 52"/>
</svg>
```

A stylesheet might add fill, stroke, opacity, a transform, or references to a clip path and gradient. Donner does not flatten all of that into a path at parse time. It preserves authored structure, then derives the state required for queries and rendering.

![One SVG path from source to backend replay](ecs-path-pipeline.svg)

### 1. Parse source into document state

`SVGParser::ParseSVG` parses XML and SVG-specific grammars. Elements become entities connected by tree components. Raw attributes, classes, IDs, path data, and presentation attributes remain available to later systems and the public facade.

The path's `d` attribute is parsed into Donner's path representation. CSS rules are parsed separately so selectors and cascade order can be evaluated against the finished document tree.

### 2. Compute style, geometry, and references

Before rendering, `RendererUtils::prepareDocumentForRendering` drives `RenderingContext`. It computes the style cascade and inheritance, resolves lengths and transforms, builds shadow trees where SVG semantics require them, and derives geometry and text state.

This is where raw author input becomes render-ready meaning:

- presentation attributes and matching CSS declarations become computed properties;
- transforms are composed into element-to-canvas mappings;
- fills and strokes resolve to colors, gradients, patterns, or `none`;
- clips, masks, markers, filters, and `<use>` references resolve to their target state; and
- renderable instances receive deterministic draw order.

### 3. Instantiate `RenderingInstanceComponent`

Each renderable instance gets a `RenderingInstanceComponent`. It is not merely a copy of the source element. It stores resolved, per-render information such as draw order, visibility, transforms, isolated-layer state, clip and mask references, markers, and resolved paints.

Shadow content can produce a rendering instance whose style or placement differs from the source entity it represents. Keeping source identity and render identity separate lets `<use>`, markers, patterns, masks, and filter fragments participate in normal traversal without pretending they are ordinary authored children.

### 4. Traverse through `RendererDriver`

`RendererDriver` walks rendering instances in draw order. It turns resolved ECS state into backend-neutral operations:

- begin and end a frame;
- push and pop transforms and clips;
- open and composite isolated, filter, and mask layers;
- set paint state; and
- draw paths, rectangles, ellipses, images, and text.

An element with group opacity, for example, cannot be implemented by multiplying every child alpha independently. The driver opens an offscreen isolated layer, draws the subtree into it, then composites the completed layer at the requested opacity.

![Direct drawing and isolated layer command flow](ecs-command-flow.svg)

### 5. Capture an immutable `RenderSnapshot`

For ordinary document snapshot capture, `RendererDriver` first prepares the live document, then traverses it through `RenderSnapshotRecorder`. The recorder implements `RendererInterface`, but instead of rasterizing, it stores the operations and snapshot-owned resources in a `RenderSnapshot`.

The result is an immutable command stream tagged with the source document revision. Replay does not dereference the live document registry. If the DOM changes during or after capture, those edits appear in a later snapshot rather than mutating the stream already being replayed.

There is one important nuance: capture can ask the selected backend to create offscreen instances while preparing filters, masks, or sub-documents. The persistent representation is the recorded snapshot, but capture is not a claim that every preparation step is backend-free.

### 6. Replay into tiny-skia or Geode

`RenderSnapshot::replay` sends the stored operations to a concrete `RendererInterface` implementation. The same high-level sequence can target:

- tiny-skia, the software library and CLI default; or
- Geode, the WebGPU renderer used by the editor.

Backends own rasterization details and resource strategy. The driver owns SVG traversal and compositing semantics. That separation lets Donner compare backends against the same document-level intent.

## What is cached, and what is rebuilt

The source document is retained. Computed components and rendering instances are derived state that can be invalidated when relevant DOM or style data changes. A `RenderSnapshot` is a retained, immutable product of one prepared document revision. It is safe to replay, but it is not the document and does not become the next frame automatically.

This produces three useful layers:

1. Public, mutable document state.
2. Internal computed and render-tree state derived from that document.
3. An immutable backend command stream for one captured revision.

## Primary source map

- [System architecture](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/architecture.md)
- [ECS architecture](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/docs/ecs.md)
- [`RenderingContext`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/RenderingContext.h)
- [`RenderingInstanceComponent`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/components/RenderingInstanceComponent.h)
- [`RendererDriver`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/RendererDriver.cc)
- [`RenderSnapshot`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/RenderSnapshot.h)
- [`RendererInterface`](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/RendererInterface.h)

Return to the [Donner overview](/docs/donner), or continue with [Geode, a Slug-inspired SVG renderer](/docs/donner/geode-slug-renderer).
