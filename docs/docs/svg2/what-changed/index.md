---
title: What SVG 2 actually changed
route: /docs/svg2/what-changed
kind: doc
summary: Practical SVG 2 changes, their SVG 1.1 baseline, and separate implementation notes for browsers and Donner.
updated: 2026-07-12
order: 40
---

SVG 2 is not one feature switch. It modernizes SVG by aligning more of the language with CSS and the web platform, but individual features have different implementation histories. The useful question is not "does this engine support SVG 2?" It is "does this engine support the feature this document uses?"

This note separates four things:

1. what SVG 1.1 defined;
2. what SVG 2 changed;
3. what current browser evidence says; and
4. what Donner implements at public revision [`f60783846`](https://github.com/jwmcglynn/donner/tree/f60783846dfe0e205bd544879c869d8b8b0e1a67).

Browser notes were checked on July 12, 2026 against MDN browser-compat-data and the current W3C specifications. They are feature-level guidance, not a promise about every SVG context.

## Feature matrix

| Capability | SVG 1.1 baseline | SVG 2 change | Browser status, checked 2026-07-12 | Donner at `f60783846` |
| --- | --- | --- | --- | --- |
| Geometry through CSS | Shape geometry lived primarily in attributes. Presentation attributes already existed for properties such as `fill`. | Geometry attributes such as `cx`, `cy`, `r`, `x`, `y`, `width`, and `height` are defined as CSS properties on the elements where they apply. | Common geometry properties are implemented in current Chrome, Firefox, and Safari. MDN BCD records `cx` from Chrome 43, Firefox 69, and Safari 9. | Implemented for shape attributes and CSS declarations, with public component and element tests. |
| Unprefixed `href` | References commonly used `xlink:href` from the XLink namespace. | Referencing elements use `href`; legacy `xlink:href` remains relevant for compatibility. | Current browser engines accept unprefixed `href` on common referencing elements. Test older embedded viewers when they matter. | `href` is primary and `xlink:href` is accepted as a legacy alias in parser and element APIs. |
| Automatic text wrapping | SVG 1.1 positioned text explicitly. Authors normally created lines with `tspan` elements. | A positive `inline-size` establishes an inline content measure for SVG text, with content-area and overflow rules. | The general CSS property is widely implemented, but SVG text wrapping behavior remains less portable than ordinary HTML layout. Keep an explicit-line fallback for critical graphics. | Positive `inline-size` performs horizontal greedy wrapping. Vertical writing and the full CSS text-layout surface are not claimed. |
| `paint-order` | Fill, stroke, and markers used the normal painting order. | Authors can reorder fill, stroke, and markers without duplicating geometry. | MDN BCD records full support from Chrome 123, Firefox 60, and Safari 11, with earlier partial implementations in Chrome and Safari. | Parsed and rendered for shapes. Text spans carry paint-order state, but backend-specific text behavior should be checked against current tests. |
| `context-fill` and `context-stroke` | Reused marker content normally needed its own explicit paint. | Referenced content can inherit the context element's fill or stroke paint. | Support depends on the referencing context and paint-server details. Test the exact marker or reused-resource case and provide explicit paint fallback when portability is critical. | Implemented through computed context paint, including marker and external-resource paths, with TinySkia and Geode handling. |

The first row is easy to misdescribe. SVG 1.1 already had presentation attributes that mapped properties such as `fill` and `stroke` into CSS. SVG 2's change was to define geometry itself as properties.

## Geometry becomes styleable

SVG 1.1 authoring:

```svg
<circle cx="50" cy="50" r="40" fill="seagreen"/>
```

SVG 2 can move the geometry into a style rule:

```svg
<style>
  .status-dot { cx: 50px; cy: 50px; r: 40px; }
</style>
<circle class="status-dot" fill="seagreen"/>
```

That lets normal selector matching, cascade, and CSS animation participate in geometry where the property applies. It does not make every attribute a CSS property, and applicability still matters.

![The same circle geometry expressed as attributes and as CSS properties](svg2-geometry-properties.svg)

A conservative fallback keeps geometry attributes in the markup, then overrides them from CSS. Engines without geometry-property support still receive a usable shape.

## Text can have a content measure

SVG 1.1 text layout is explicit. A portable multi-line label uses positioned `tspan` elements:

```svg
<text x="12" y="28">
  <tspan x="12" dy="0">A deliberately long</tspan>
  <tspan x="12" dy="1.2em">label in two lines</tspan>
</text>
```

SVG 2 defines content-area layout. A positive `inline-size` can give text a wrapping measure:

```svg
<text x="12" y="28" inline-size="170">
  A deliberately long label that wraps in its content area.
</text>
```

![Explicit SVG 1.1 lines beside an SVG 2 text content area](svg2-text-wrap.svg)

This is a meaningful simplification for generated diagrams, but it needs a fallback. Browser support for the `inline-size` CSS property on ordinary boxes does not by itself prove the complete SVG text-layout algorithm. For diagrams that must render identically everywhere, retain explicit line breaks or generate them during authoring.

Donner's pinned implementation supports a bounded horizontal form: a positive measure greedily wraps text into lines. It does not claim all CSS writing modes or every SVG 2 text-flow feature.

## Paint order without duplicate shapes

A thick stroke can cover the edge of a fill when the normal order paints fill first and stroke second. `paint-order="stroke fill"` paints the stroke first and the fill over its inner half:

```svg
<text x="12" y="70"
      fill="white" stroke="midnightblue" stroke-width="10"
      paint-order="stroke fill">SVG</text>
```

![Normal fill and stroke order compared with stroke then fill](svg2-paint-order.svg)

This changes painting, not geometry. It is useful for outlined text and icons because the author does not need duplicate elements just to control stacking.

## References use `href`

SVG 2 aligns referencing elements with the web platform's unprefixed `href`:

```svg
<use href="#symbol" x="20"/>
<textPath href="#curve">Text on a path</textPath>
```

When old standalone viewers are in scope, authoring tools may emit both `href` and `xlink:href`. New code should treat `href` as the primary form rather than requiring an XLink namespace for ordinary references.

## Context paint makes reusable markers reusable

A marker can follow the paint of the path that references it:

```svg
<marker id="arrow" orient="auto-start-reverse">
  <path d="M0,0 L10,5 L0,10 z" fill="context-stroke"/>
</marker>
<path d="M10,20 H180" stroke="tomato" marker-end="url(#arrow)"/>
```

The same marker definition can follow different stroke paints. When the target engine does not support context paint in the required referencing context, use separate explicitly painted marker definitions.

## What to do in production

- Choose a feature, not a version label.
- Keep minimal fallbacks for geometry and text when old or embedded viewers matter.
- Test the exact context: a property working on one element does not prove every element, paint server, marker, or shadow-tree case.
- Pin Donner claims to a public revision and link the relevant tests.
- Recheck dated browser evidence when a document depends on a historically uneven feature.

## Primary sources

- [SVG 1.1 Second Edition](https://www.w3.org/TR/SVG11/)
- [SVG 1.1 presentation attributes](https://www.w3.org/TR/SVG11/styling.html#UsingPresentationAttributes)
- [SVG 2 changes from SVG 1.1](https://www.w3.org/TR/SVG2/changes.html)
- [SVG 2 geometry properties](https://www.w3.org/TR/SVG2/geometry.html)
- [SVG 2 styling](https://www.w3.org/TR/SVG2/styling.html)
- [SVG 2 text layout](https://www.w3.org/TR/SVG2/text.html)
- [MDN browser-compat-data](https://github.com/mdn/browser-compat-data)
- [Donner geometry-property tests](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/tests/SVGCircleElement_tests.cc)
- [Donner SVG 2 property registry](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/properties/PropertyRegistry.h)
- [Donner text wrapping regression](https://github.com/jwmcglynn/donner/blob/f60783846dfe0e205bd544879c869d8b8b0e1a67/donner/svg/renderer/testdata/text_inline_size_wrap.svg)

Continue with the [Donner overview](/docs/donner), or return to the [docs index](/docs).
