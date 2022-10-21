---
draft: true
---
import Figure from '@site/src/components/figure'

# Donner SVG

## What is Donner?

https://github.com/jwmcglynn/donner

Donner is a modern C++20 SVG rendering library, written as a hobby project which intends to provide
an easily embeddable SVG support into apps and games, enabling browser-level functionality without
the browser.

Currently, Donner includes:
- SVG2 core functionality, such as shapes, fills, strokes, and gradients.
- CSS3 parsing and cascading support, with a hand-rolled library.
- An [EnTT](https://github.com/skypjack/entt) ECS-backed document tree.
- A SVG DOM-style API to traverse, inspect, and modify documents in memory.
- A two-phase renderer, which builds and caches a rendering tree for efficient frame-based rendering.

Donner currently renders with Skia as core functionality is being implemented.  While Skia is powerful, it adds a lot of code size so alternative approaches may be considered in the future.


## High-level Architecture

import ContainerSvg from './Container.svg'
import {C4Diagram, C4Box, Connection} from '@site/src/components/arch_diagram';

<Figure caption="System context diagram, Donner SVG Library">
  <C4Diagram>
    <C4Box title="Donner Library User" type="Person">
     An app or game with the Donner library integrated.
    </C4Box>
    <C4Box title="Donner" type="Software System" y="300">
      Parses SVG files, exposes the SVG document model, and computes a rendering tree.
    </C4Box>
    <Connection from="Donner Library User" to="Donner">
      Loads SVG files and optionally modifies their contents
    </Connection>
    <C4Box title="Rendering backend" type="Software System" x="400" y="300" existing="true">
      Parses SVG files, exposes the SVG document model, and computes a rendering tree.
    </C4Box>
    <Connection from="Donner" to="Rendering backend">
      Dispatches draw calls
    </Connection>
    <Connection from="Rendering backend" to="Donner Library User">
      Produces rendered image buffer
    </Connection>
  </C4Diagram>
</Figure>

At its core, Donner is an SVG engine. Instead of treating SVGs as static images, they are dynamic scenes which can be modified, animated, or transformed.

Many SVG libraries load an SVG, and render and image as an output, but browsers are different: SVG in browsers is a graphical version of HTML, and HTML isn't static: It can be queried, modified, and styled.

At its core, Donner allows loading SVGs, interacting with them through the Donner API, and then transforms the in-memory representation of the document into draw commands to render the document each frame.

Donner does not render the document itself, but instead uses Skia to do the rendering, which is the same library that Chrome uses. Skia technically supports rendering SVGs, but Donner provides a more browser-like feature set.


<Figure caption="Container diagram, Donner SVG Library">
  <C4Diagram>
    <C4Box title="Donner Library User" x="300" type="Person">
     An app or game with the Donner library integrated.
    </C4Box>
    <Connection from="Donner Library User" to="Parser Suite">
      Loads SVG documents using
    </Connection>
    <Connection from="Donner Library User" to="API Frontend">
      Inspects or modifies the SVG document using
    </Connection>
    <C4Box title="Parser Suite" type="Container: Library" y="200">
      Uses rapidxml_ns to parse XML and contains hand-rolled parsers for SVG components such as paths, transforms, lengths, etc.
    </C4Box>
    <Connection from="Parser Suite" to="Styling">
      Parses and instantiates styling with
    </Connection>
    <Connection from="Parser Suite" to="Document Model">
      Creates and instantiates the
    </Connection>
    <C4Box title="API Frontend" type="Container: ECS-based Library" x="375" y="200">
      Provides a DOM-style API to allow accessing and modifying the SVG document tree.
    </C4Box>
    <Connection from="API Frontend" to="Document Model">
      Translates API calls into
    </Connection>
    <C4Box title="Rendering backend" type="Software System" x="700" y="300" existing="true">
      Parses SVG files, exposes the SVG document model, and computes a rendering tree.
    </C4Box>
    <Connection from="Rendering backend" to="Donner Library User">
      Produces rendered image buffer
    </Connection>
    <C4Box title="Styling" type="Container: Library" y="450">
      Provides a DOM-style API to allow accessing and modifying the SVG document tree.
    </C4Box>
    <Connection from="Styling" to="CSS">
      Parses CSS stylesheets, properties, and attributes with
    </Connection>
    <C4Box title="Document Model" type="Container: Library" x="325" y="450">
      Provides a DOM-style API to allow accessing and modifying the SVG document tree.
    </C4Box>
    <C4Box title="CSS" type="Container: Library" y="700">
      Parses CSS stylesheets, handles property inheritance, and evaluates CSS selectors.
    </C4Box>
    <C4Box title="Renderer" type="Container: Library" x="600" y="700">
      Instantiates the rendering tree from the document model and translates that to draw calls.
    </C4Box>
    <Connection from="Renderer" to="Document Model">
      Accesses document tree
    </Connection>
    <Connection from="Renderer" to="Rendering backend">
      Dispatches draw calls
    </Connection>
  </C4Diagram>
</Figure>

- Parser
  - Parses XML with rapidxml_ns
  - Parser suite for SVG components, such as paths, transforms, lengths, etc.
- ECS Document Model
- API Frontend
- Renderer
- CSS
  - Hand-rolled CSS3 parser
  - Cascading and selector logic
  - SVG property registry
- Base library
  - String, math, and parsing helpers
  - Vector2, RcString, NumberParser
- Test Suite
