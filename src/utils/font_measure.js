var fontkit = require('fontkit');
import fontData from '!!binary-loader!./../../static/font/Inter-Regular.woff2';

function toBuffer(binaryDataStr) {
  let array = new Uint8Array(binaryDataStr.length);
  for (let i = 0; i < binaryDataStr.length; ++i) {
    array[i] = binaryDataStr.charCodeAt(i);
  }

  return array;
}

// Cache since font creation is slow.
const font = fontkit.create(toBuffer(fontData));

/**
 * Measure the font metrics of the given text using the Inter Regular font.
 * 
 * @param {string} text to measure 
 * @param {number} fontSize in pixels
 * @returns {{width: number, ascent: number, descent: number, lineSpacing: number}} dict containing
 *   font metrics, all numbers positive
 */
export function measureInterText(text, fontSize) {
  const glyphRun = font.layout(text);

  const scale = fontSize / font.unitsPerEm;
  const ascent = Math.abs(font.ascent * scale);
  const descent = Math.abs(font.descent * scale);

  return {
    width: glyphRun.advanceWidth * scale,
    ascent,
    descent,
    lineSpacing: (ascent + descent) * 1.2, // Scale the height by 1.2 to add more padding.
  };
}
