import React from 'react';
import PropTypes from 'prop-types';
import styles from './arch_diagram.module.css';
import ExecutionEnvironment from '@docusaurus/ExecutionEnvironment';
import BrowserOnly from '@docusaurus/BrowserOnly';

const boxWidth = 240;
const boxPadding = 10;
const titleFont = "bold 20px sans-serif";
const typeFont = "normal 10px sans-serif";
const descriptionFont = "normal 13px sans-serif";
const labelFont = "bold 13px sans-serif";

function measureText(text, font) {
  if (ExecutionEnvironment.canUseDOM) {
    const canvas = document.createElement("canvas");
    const context = canvas.getContext("2d");
    context.font = font;
    return context.measureText(text);
  } else {
    return {
      width: text.length * 10,
      fontBoundingBoxAscent: 10,
      fontBoundingBoxDescent: 10,
    };
  }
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
  let maxLength = 0;
  for (let i = 0; i < words.length; ++i) {
    if (currentLength + lengths[i] > width) {
      result.push(line);
      line = words[i];
      maxLength = Math.max(maxLength, currentLength);
      currentLength = lengths[i];
    } else {
      currentLength += lengths[i];
      line += " " + words[i];
    }
  }

  if (line != "") {
    result.push(line);
  }

  return [result, Math.max(maxLength, currentLength)];
}

function textBoxInfo(text, font, width) {
  const [lines, maxLength] = splitLines(text, font, width);
  const measure = measureText(text, font);
  const lineHeight = 1.2 * (measure.fontBoundingBoxAscent + measure.fontBoundingBoxDescent);

  return {
    lines: lines,
    measure: measure,
    lineHeight: lineHeight,
    actualWidth: maxLength,
  };
}

function textBoxHeight(info) {
  return info.lineHeight * info.lines.length + 15;
}

/**
 * 2D Vector class, for storing x/y coordinate data.
 */
class Vec2 {
  /**
   * @param {Number} x 
   * @param {Number} y 
   */
  constructor(x, y) {
    this.x = +x;
    this.y = +y;
  }

  /**
   * Add, operator+
   * 
   * @param {Vec2} otherVec
   * @returns {Vec2} sum vector
   */
  add(otherVec) {
    return new Vec2(this.x + otherVec.x, this.y + otherVec.y);
  }

  /**
   * Subtract, operator-
   * 
   * @param {Vec2} otherVec
   * @returns {Vec2} difference vector
   */
  subtract(otherVec) {
    return new Vec2(this.x - otherVec.x, this.y - otherVec.y);
  }

  /**
   * Scale the vector by a number
   * 
   * @param {Number} scale multiplier
   * @returns {Vec2} scaled vector
   */
  scale(scale) {
    return new Vec2(this.x * scale, this.y * scale);
  }

  /**
   * Get the length of the vector.
   * 
   * @returns {Number} length of the vector
   */
  length() {
    return Math.sqrt(this.x * this.x + this.y * this.y);
  }

  /**
   * @returns {string} string representation of the vector
   */
  toString() {
    return `(${this.x}, ${this.y})`;
  }
}

class Box2 {
  /**
   * @param {Vec2} topLeft 
   * @param {Vec2} size 
   */
  constructor(topLeft, size) {
    this.topLeft = topLeft;
    this.size = size;
  }

  /**
   * @returns {Vec2} Bottom right coordinate.
   */
  bottomRight() {
    return this.topLeft.add(this.size);
  }

  /**
   * @returns {Vec2} Box center coordinate.
   */
  center() {
    return this.topLeft.add(this.size.scale(0.5));
  }

  /**
   * Gets the attachment point on this box, given the destination box location.
   * 
   * There are four possible attachment points, counted in clockwise order:
   * 
   *    +---1---+
   *    |       |
   *    4       2
   *    |       |
   *    +---3---+
   * 
   * The attachment point chosen is the closest one to the destination.
   * 
   * @param {Vec2} dest Destination coordinate.
   * @returns {Vec2} Attachment point coordinate.
   */
  findAttachment(dest) {
    const points = [
      new Vec2(this.center().x, this.topLeft.y),
      new Vec2(this.bottomRight().x, this.center().y),
      new Vec2(this.center().x, this.bottomRight().y),
      new Vec2(this.topLeft.x, this.center().y),
    ];

    const weights = [1.0, 1.15, 1.0, 1.15];

    const closestPoint = points.map((point, index) => [dest.subtract(point).length() * weights[index], point]).reduce((previous, current) => {
      return previous[0] < current[0] ? previous : current;
    })[1];

    return closestPoint;
  }

}

class MultilineTextBox extends React.Component {
  static propTypes = {
    /** Box x coordinate, default 0 */
    x: PropTypes.number,
    /** Box y coordinate, default 0 */
    y: PropTypes.number,
    /** Font string, for example "normal 10px sans-serif" */
    font: PropTypes.string,
    /** Width of the text box */
    width: PropTypes.number,
    /** Additional padding on left and right edges */
    padding: PropTypes.number,
    /** Draw a background text box (for labels) */
    background: PropTypes.bool,
    /** If true, center the text vertically as well */
    centerY: PropTypes.bool,
  };

  static defaultProps = {
    padding: 0,
    x: 0,
    y: 0,
    background: false,
    centerY: false,
  };

  constructor(props) {
    super(props);
    this.pos = new Vec2(props.x || 0, props.y || 0);
  }

  render() {
    const padding = this.props.padding || 0;
    const info = textBoxInfo(this.props.children, this.props.font, this.props.width - padding * 2);

    let pos = this.pos;
    if (this.props.centerY) {
      pos = new Vec2(pos.x, pos.y - (textBoxHeight(info) - 10) / 2);
    }

    const text = [];
    for (let i = 0; i < info.lines.length; i++) {
      const line = info.lines[i];
      text.push(<text key={i} className={this.props.className} x={pos.x + this.props.width / 2} y={pos.y + info.measure.fontBoundingBoxAscent + i * info.lineHeight} style={{ font: this.props.font }}>{line}</text>);
    }

    return <>
      {
        this.props.background &&
        <rect className={styles.labelBackground} x={pos.x + 5} y={pos.y} width={info.actualWidth} height={info.lineHeight * info.lines.length} />
      }
      {text}
    </>;
  }
}

export class C4Diagram extends React.Component {
  render() {
    /**
     * @type {Array<{name: string, box: Box2}>}
     */
    const boxes = {};
    const childrenArray = React.Children.toArray(this.props.children);

    const boxElms = [];
    const arrowElms = [];
    let svgSize = new Vec2(0, 0);

    for (const key in childrenArray) {
      const child = childrenArray[key];

      if (child.props.mdxType == 'C4Box') {
        const height = 50 + textBoxHeight(textBoxInfo(child.props.children, descriptionFont, boxWidth - 2 * boxPadding));
        boxes[child.props.title] = new Box2(
          new Vec2(child.props.x || 0, child.props.y || 0),
          new Vec2(boxWidth, height)
        );
        const bottomRight = boxes[child.props.title].bottomRight();
        svgSize = new Vec2(Math.max(svgSize.x, bottomRight.x), Math.max(svgSize.y, bottomRight.y));

        boxElms.push(child);
      }
    }

    for (const key in childrenArray) {
      const child = childrenArray[key];

      if (child.props.mdxType == 'Connection') {
        const from = boxes[child.props.from];
        const to = boxes[child.props.to];

        const start = from.findAttachment(to.center());
        let end = to.findAttachment(start);

        // The arrowhead protrudes slightly longer than the line, otherwise the line may be
        // visible at the point. Shorten the line to compensate.
        const arrowHeadLength = 10;
        const len = end.subtract(start).length();
        const vec = end.subtract(start).scale(1 / len);
        end = start.add(vec.scale(len - arrowHeadLength));

        arrowElms.push(
          <RenderedConnection key={child.key} start={start} end={end}>
            {child.props.children}
          </RenderedConnection>
        );
      }
    }

    return (
      <svg width={svgSize.x} height={svgSize.y}>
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
}

class RenderedConnection extends React.Component {
  static propTypes = {
    start: PropTypes.instanceOf(Vec2),
    end: PropTypes.instanceOf(Vec2),
  };

  render() {
    const { start, end, children } = this.props;

    const extent = end.subtract(start);
    let width = Math.abs(extent.y) < 50 ? Math.abs(extent.x) * 0.6 : Math.max(Math.abs(extent.x), 200);
    const center = start.add(extent.scale(0.5));

    return <>
      <line x1={start.x} y1={start.y} x2={end.x} y2={end.y} />
      <MultilineTextBox className={styles.label} background={true} centerY={true} x={center.x - width / 2} y={center.y} width={width} font={labelFont}>
        {children}
      </MultilineTextBox>
    </>
  }
};

export class Connection extends React.Component {
  static propTypes = {
    from: PropTypes.string,
    to: PropTypes.string,
  };
}

export function C4Box({ x, y, title, type, children, existing }) {
  const descriptionHeight = textBoxHeight(textBoxInfo(children, descriptionFont, boxWidth - 2 * boxPadding));

  let style = styles.mid_blue;
  if (existing) {
    style = styles.gray;
  } else if (type == "Person") {
    style = styles.dark_blue;
  }

  const transform = "translate(" + (x || 0) + " " + (y || 0) + ")";

  return (
    <g className={style} transform={transform}>
      <rect width={boxWidth} height={descriptionHeight + 50} />
      <text x={boxWidth / 2} y={24} width={boxWidth - 2 * boxPadding} style={{ font: titleFont }}>
        {title}
      </text>
      <text x={boxWidth / 2} y={45} style={{ font: typeFont }}>[{type}]</text>
      <g transform="translate(0 55)">
        <MultilineTextBox width={boxWidth} font={descriptionFont} padding={boxPadding}>
          {children}
        </MultilineTextBox>
      </g>
    </g>
  );
};
