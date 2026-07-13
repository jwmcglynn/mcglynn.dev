---
title: "Historical: Building SVG diagrams in Docusaurus"
route: /docs/about-docs/docusaurus-svg
kind: doc
summary: Lessons from laying out C4-style SVG diagrams during static site generation.
updated: 2026-07-12
order: 50
---

> **Historical status.** This page records the former Docusaurus, React, and fontkit implementation. The current site is generated from Markdown by Zig and serves diagrams as static assets.

The earlier docs generated [C4 diagrams](/docs/about-docs/c4-diagrams) as SVG from React components. This page records the interesting part of that experiment: laying out boxes and text without relying on browser layout.

## Boxes and text

An SVG box is a rectangle with several text runs layered on top:

```jsx
<C4Box title="Box Title" type="Type" existing="true">
  Description, which can span several lines and change the box height.
</C4Box>
```

Unlike an HTML `div`, an SVG `rect` does not resize itself around its children. SVG text also lacks broadly supported automatic wrapping, so the renderer must know both the width of each line and the final height before it positions connected nodes.

SVG 2 specifies wrapped text through `inline-size`, and SVG Tiny introduced `textArea`, but neither provided the browser coverage this site needed. `foreignObject` can embed HTML layout inside SVG, but it carries compatibility and export tradeoffs.

## Measuring text

The browser Canvas API can measure a string:

```jsx
const context = document.createElement('canvas').getContext('2d');
context.font = '14px Inter';
const metrics = context.measureText('This is some sample text.');
```

That works in the browser, but the old site also rendered pages on the server. Adding a native Canvas implementation pulled in a much larger graphics stack than the diagram code justified.

The site instead used `fontkit` and an embedded Inter font. Given a glyph run and the font's units per em, the renderer could scale the advance width and vertical metrics to the requested font size:

```js
const glyphRun = font.layout(text);
const scale = fontSize / font.unitsPerEm;

return {
  width: glyphRun.advanceWidth * scale,
  ascent: Math.abs(font.ascent * scale),
  descent: Math.abs(font.descent * scale),
};
```

The result did not need pixel-perfect agreement with every platform. It needed to make the box tall enough, choose line breaks deterministically, and produce identical server and initial client markup.

## Wrapping algorithm

The practical algorithm was deliberately small:

1. Split the description into words.
2. Append words to the current line while the measured width stays under the box width.
3. Start a new line when adding the next word would overflow.
4. Compute the box height from header padding, line count, and line spacing.
5. Place outgoing connections only after the final box bounds are known.

This approach also made failure modes explicit. A single word wider than the box could be allowed to overflow, scaled, or split according to a documented rule.

## What changed

The custom diagram components demonstrated that static SVG generation could work, but they also made ordinary docs depend on React, a font parser, browser hydration, and a substantial client bundle. The current site stores diagrams as static assets and keeps authored pages as portable Markdown.

That is a better boundary for a small personal site. Diagram generation can still become a separate compiled tool later without becoming part of the Markdown grammar.
