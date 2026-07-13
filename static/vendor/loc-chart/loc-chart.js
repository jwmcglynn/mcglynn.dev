const SVG_NS = "http://www.w3.org/2000/svg";
const MAX_ROWS = 240;
const SERIES_COLORS = {
  code: "#72c48f",
  docs: "#e6aa64",
  other: "#8eb7ee",
  "tiny-skia-cpp": "#cf8ee8",
};

function svgElement(name, attributes = {}) {
  const element = document.createElementNS(SVG_NS, name);
  for (const [key, value] of Object.entries(attributes)) {
    element.setAttribute(key, String(value));
  }
  return element;
}

function readChart(figure) {
  const table = figure.querySelector("table");
  const svg = figure.querySelector(".loc-chart-live svg");
  const output = figure.querySelector(".loc-chart-live output");
  const fallback = figure.querySelector(".loc-chart-fallback");
  const live = figure.querySelector(".loc-chart-live");
  const buttons = [...figure.querySelectorAll("button[data-loc-series]")];
  if (!table || !svg || !output || !fallback || !live || buttons.length === 0) return null;

  const headers = [...table.querySelectorAll("thead th[data-series]")].map((cell, index) => ({
    key: cell.dataset.series,
    label: cell.textContent.trim(),
    index,
  }));
  if (headers.length === 0 || headers.length > 4) return null;

  const rows = [...table.querySelectorAll("tbody tr")];
  if (rows.length < 2 || rows.length > MAX_ROWS) return null;
  const data = rows.map((row) => {
    const cells = [...row.querySelectorAll("th, td")];
    if (cells.length !== headers.length + 1) throw new Error("invalid chart row");
    const values = headers.map((header) => {
      const value = Number(cells[header.index + 1].textContent);
      if (!Number.isFinite(value) || value < 0 || value > 1_000_000_000) throw new Error("invalid chart value");
      return value;
    });
    return { date: cells[0].textContent.trim(), values };
  });

  return { table, svg, output, fallback, live, buttons, headers, data };
}

function initializeChart(figure) {
  let chart;
  try {
    chart = readChart(figure);
  } catch {
    return;
  }
  if (!chart) return;

  const active = new Set(chart.headers.map((header) => header.key));
  let selectedIndex = chart.data.length - 1;
  const left = 82;
  const right = 970;
  const top = 42;
  const bottom = 430;

  function updateOutput() {
    const row = chart.data[selectedIndex];
    const values = chart.headers
      .filter((header) => active.has(header.key))
      .map((header) => `${header.label}: ${row.values[header.index].toLocaleString()}`);
    chart.output.textContent = `${row.date}. ${values.join(". ")}.`;
  }

  function render() {
    const enabled = chart.headers.filter((header) => active.has(header.key));
    if (enabled.length === 0) return;
    const maxValue = Math.max(1, ...chart.data.flatMap((row) => enabled.map((header) => row.values[header.index])));
    chart.svg.replaceChildren();

    chart.svg.append(svgElement("rect", { x: 0, y: 0, width: 1000, height: 520, rx: 18, fill: "#101612" }));
    for (let step = 0; step <= 4; step += 1) {
      const y = bottom - ((bottom - top) * step) / 4;
      chart.svg.append(svgElement("line", { x1: left, x2: right, y1: y, y2: y, stroke: "#33423a", "stroke-width": 1 }));
      const label = svgElement("text", { x: left - 14, y: y + 9, "text-anchor": "end", fill: "#9aa9a0", "font-size": 28 });
      label.textContent = Math.round((maxValue * step) / 4).toLocaleString();
      chart.svg.append(label);
    }

    const xAt = (index) => left + ((right - left) * index) / (chart.data.length - 1);
    const yAt = (value) => bottom - ((bottom - top) * value) / maxValue;

    for (const header of enabled) {
      const points = chart.data.map((row, index) => `${xAt(index)},${yAt(row.values[header.index])}`).join(" ");
      chart.svg.append(svgElement("polyline", {
        points,
        fill: "none",
        stroke: SERIES_COLORS[header.key] || "#ffffff",
        "stroke-width": 5,
        "stroke-linecap": "round",
        "stroke-linejoin": "round",
      }));
    }

    const startLabel = svgElement("text", { x: left, y: 478, fill: "#9aa9a0", "font-size": 26 });
    startLabel.textContent = chart.data[0].date;
    chart.svg.append(startLabel);
    const endLabel = svgElement("text", { x: right, y: 478, "text-anchor": "end", fill: "#9aa9a0", "font-size": 26 });
    endLabel.textContent = chart.data[chart.data.length - 1].date;
    chart.svg.append(endLabel);

    const selectionX = xAt(selectedIndex);
    chart.svg.append(svgElement("line", { x1: selectionX, x2: selectionX, y1: top, y2: bottom, stroke: "#f4f7f4", "stroke-width": 2, "stroke-dasharray": "6 6" }));
    for (const header of enabled) {
      chart.svg.append(svgElement("circle", {
        cx: selectionX,
        cy: yAt(chart.data[selectedIndex].values[header.index]),
        r: 8,
        fill: SERIES_COLORS[header.key] || "#ffffff",
        stroke: "#101612",
        "stroke-width": 3,
      }));
    }
    updateOutput();
  }

  for (const button of chart.buttons) {
    button.addEventListener("click", () => {
      const key = button.dataset.locSeries;
      if (!key) return;
      if (active.has(key) && active.size === 1) return;
      if (active.has(key)) active.delete(key); else active.add(key);
      button.setAttribute("aria-pressed", String(active.has(key)));
      render();
    });
  }

  chart.svg.addEventListener("pointermove", (event) => {
    const bounds = chart.svg.getBoundingClientRect();
    const fraction = Math.min(1, Math.max(0, (event.clientX - bounds.left) / bounds.width));
    selectedIndex = Math.round(fraction * (chart.data.length - 1));
    render();
  });
  chart.svg.addEventListener("keydown", (event) => {
    if (event.key === "ArrowLeft") selectedIndex = Math.max(0, selectedIndex - 1);
    else if (event.key === "ArrowRight") selectedIndex = Math.min(chart.data.length - 1, selectedIndex + 1);
    else if (event.key === "Home") selectedIndex = 0;
    else if (event.key === "End") selectedIndex = chart.data.length - 1;
    else return;
    event.preventDefault();
    render();
  });

  render();
  chart.live.hidden = false;
  chart.fallback.hidden = true;
}

for (const figure of document.querySelectorAll("[data-loc-chart]")) {
  initializeChart(figure);
}
