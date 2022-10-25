var fontKit = require('fontkit');
import fontData from '!!binary-loader!./../../static/font/Inter-Regular.woff2';

function toBuffer(binAsString) {
  let array = new Uint8Array(binAsString.length);
  for (let i = 0; i < binAsString.length; i++) {
    array[i] = binAsString.charCodeAt(i);
  }

  return array;
}

const fontDataBuffer = toBuffer(fontData);
const font = fontKit.create(fontDataBuffer);

/**
 * @param {string} text to measure 
 * @param {number} fontSize in pixels
 * @returns {number} width of text in pixels
 */
export function measureInterText(text, fontSize) {
  const glyphRun = font.layout(text);
  const fontWidth = glyphRun.advanceWidth;

  const ascent = Math.abs(font.ascent / font.unitsPerEm * fontSize);
  const descent = Math.abs(font.descent / font.unitsPerEm * fontSize);

  return {
    width: fontWidth / font.unitsPerEm * fontSize,
    fontBoundingBoxAscent: ascent,
    fontBoundingBoxDescent: descent,
    lineSpacing: (ascent + descent) * 1.2,
  };
}
