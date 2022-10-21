import React from 'react';
import styles from './arch_diagram.module.css';

const boxWidth = 240;
const boxPadding = 10;
const titleFont = "bold 20px sans-serif";
const typeFont = "normal 10px sans-serif";
const descriptionFont = "normal 13px sans-serif";

function measureText(text, font) {
  const canvas = document.createElement("canvas");
  const context = canvas.getContext("2d");
  context.font = font;
  return context.measureText(text);
}

function getTextWidth(text, font) {
  return measureText(text, font).width;
}

export function splitLines(text, font, width) {
  const words = text.split(" ");
  const lengths = words.map(word => getTextWidth(word + " ", font));

  const result = [];
  let line = "";
  let currentLength = 0;
  for (let i = 0; i < words.length; ++i) {
    if (currentLength + lengths[i] > width) {
      result.push(line);
      line = words[i];
      currentLength = lengths[i];
    } else {
      currentLength += lengths[i];
      line += " " + words[i];
    }
  }

  if (line != "") {
    result.push(line);
  }

  return result;
}

function textBoxInfo(text, font, width) {
  const lines = splitLines(text, font, width);
  const measure = measureText(text, font);
  const lineHeight = 1.2 * (measure.fontBoundingBoxAscent + measure.fontBoundingBoxDescent);

  return {
    lines: lines,
    measure: measure,
    lineHeight: lineHeight
  };
}

function textBoxHeight(info) {
  return info.lineHeight * info.lines.length + 15;
}

class MultilineTextBox extends React.Component {
  constructor(props) {
    super(props);
    const info = textBoxInfo(props.children, props.font, props.width - props.padding * 2);

    this.lines = info.lines;
    this.measure = info.measure;
    this.lineHeight = info.lineHeight;
  }

  render() {
    return this.lines.map((line, index) => (
      <text key={index} x={this.props.width / 2} y={this.measure.fontBoundingBoxAscent + index * this.lineHeight} style={{ font: this.props.font }}>{line}</text>
    ));
  }
}

export function SystemContextDiagram({ children }) {
  const boxes = {};
  const childrenArray = React.Children.toArray(children);

  const boxElms = [];
  const arrowElms = [];

  for (const key in childrenArray) {
    const child = childrenArray[key];

    if (child.props.mdxType == 'C4Box') {
      const height = 50 + textBoxHeight(textBoxInfo(child.props.children, descriptionFont, boxWidth - 2 * boxPadding));
      boxes[child.props.title] = {
        width: boxWidth,
        height: height,
        x: child.props.x || 0,
        y: child.props.y || 0,
      };
      boxElms.push(child);
    }
  }

  for (const key in childrenArray) {
    const child = childrenArray[key];

    if (child.props.mdxType == 'Connection') {
      const from = boxes[child.props.from];
      const to = boxes[child.props.to];

      arrowElms.push(React.cloneElement(child,
        {
          x1: from.x + from.width / 2,
          y1: from.y + from.height,
          x2: to.x + to.width / 2,
          // The arrowhead protrudes slightly longer than the line, otherwise the line may be
          // visible at the point. Shorten the line to compensate.
          y2: to.y - 10,
        }));
    }
  }

  return (
    <svg width="600" height="450">
      <defs>
        <marker id="arrowhead" markerWidth="10" markerHeight="7"
          refX="5" refY="3.5" orient="auto">
          <polygon points="0 0, 10 3.5, 0 7" />
        </marker>
      </defs>
      {boxElms}
      {arrowElms}
    </svg>
  )
}

export function Connection({ from, to, x1, x2, y1, y2, children }) {
  return <>
    <line x1={x1} y1={y1} x2={x2} y2={y2} />
  </>
}

export function C4Box({ x, y, title, type, children }) {
  const width = boxWidth;
  const padding = boxPadding;
  const descriptionHeight = textBoxHeight(textBoxInfo(children, descriptionFont, width - 2 * padding));

  let style = styles.mid_blue;
  if (type == "Person") {
    style = styles.dark_blue;
  }

  const transform = "translate(" + (x || 0) + " " + (y || 0) + ")";

  return (
    <g className={style} transform={transform}>
      <rect width={width} height={descriptionHeight + 50} />
      <text x={width / 2} y="24px" width={width - 2 * padding} style={{ font: titleFont }}>
        {title}
      </text>
      <text x={width / 2} y="45px" style={{ font: typeFont }}>[{type}]</text>
      <g transform="translate(0 55)">
        <MultilineTextBox width={width} font={descriptionFont} padding={padding}>
          {children}
        </MultilineTextBox>
      </g>
    </g>
  );
};
