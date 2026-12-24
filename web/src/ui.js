// Small helpers for building the page. Text is always set as text, never as HTML,
// because product names come from a public database.

export function h(tag, props = {}, ...children) {
  const el = document.createElement(tag);
  for (const [key, value] of Object.entries(props ?? {})) {
    if (value === undefined || value === null || value === false) continue;
    if (key.startsWith("on")) el.addEventListener(key.slice(2), value);
    else if (key in el && key !== "list") el[key] = value;
    else el.setAttribute(key, value === true ? "" : value);
  }
  el.append(...children.flat(Infinity).filter((c) => c !== null && c !== undefined && c !== false));
  return el;
}

const SVG = "http://www.w3.org/2000/svg";
function svg(attributes, shapes) {
  const el = document.createElementNS(SVG, "svg");
  for (const [k, v] of Object.entries({ "aria-hidden": "true", ...attributes })) el.setAttribute(k, v);
  for (const [tag, props] of shapes) {
    const shape = document.createElementNS(SVG, tag);
    for (const [k, v] of Object.entries(props)) shape.setAttribute(k, v);
    el.append(shape);
  }
  return el;
}

const ICONS = {
  scan: ["M4 8V5.5A1.5 1.5 0 0 1 5.5 4H8M16 4h2.500a1.500 1.500 0 0 1 1.500 1.500V8M20 16v2.500a1.500 1.500 0 0 1-1.500 1.500H16M8 20H5.500A1.500 1.500 0 0 1 4 18.500V16", "M8 8.500v7M11 8.500v7M13.500 8.500v7M16 8.500v7"],
  nearby: ["M12 21s-6.500-5.700-6.500-11a6.500 6.500 0 0 1 13 0c0 5.300-6.500 11-6.500 11Z", "M12 12.500a2.500 2.500 0 1 0 0-5 2.500 2.500 0 0 0 0 5Z"],
  history: ["M12 20.500a8.500 8.500 0 1 0 0-17 8.500 8.500 0 0 0 0 17Z", "M12 7.500V12l3 2"],
  settings: ["M4 7h9M17 7h3M4 17h3M11 17h9", "M15 9a2 2 0 1 0 0-4 2 2 0 0 0 0 4ZM9 19a2 2 0 1 0 0-4 2 2 0 0 0 0 4Z"],
  photos: ["M7 7.500V6a2 2 0 0 1 2-2h9a2 2 0 0 1 2 2v7a2 2 0 0 1-2 2h-1.500", "M5.500 7.500h9a2 2 0 0 1 2 2V18a2 2 0 0 1-2 2h-9a2 2 0 0 1-2-2V9.500a2 2 0 0 1 2-2Z", "m4 17 3.500-3.500L11 17l2-2 3 3"],
  keyboard: ["M4.500 6h15A1.500 1.500 0 0 1 21 7.500v9a1.500 1.500 0 0 1-1.500 1.500h-15A1.500 1.500 0 0 1 3 16.500v-9A1.500 1.500 0 0 1 4.500 6Z", "M6.500 9.500h.01M10 9.500h.01M14 9.500h.01M17.500 9.500h.01M6.500 12h.01M10 12h.01M14 12h.01M17.500 12h.01M9 15h6"],
  share: ["M12 15V3.500M8 7l4-3.500L16 7", "M8 10.500H6v10h12v-10h-2"],
  heart: ["M12 20s-8-4.800-8-10.500A4.500 4.500 0 0 1 12 7a4.500 4.500 0 0 1 8 2.500C20 15.200 12 20 12 20Z"],
  trash: ["M5 7h14M10 7V4.500h4V7M7 7l.8 12.500h8.400L17 7M10.500 10.500v6M13.500 10.500v6"],
  next: ["m9 5 7 7-7 7"],
  warning: ["M12 4 2.800 20h18.400L12 4Z", "M12 10v4.500M12 17.300h.01"],
  halal: ["m6.500 12.500 3.700 3.700 7.300-8"], haram: ["m7.500 7.500 9 9M16.500 7.500l-9 9"],
  doubtful: ["M12 6v7.500M12 17.500h.01"], unknown: ["M9 9.500a3 3 0 1 1 4.500 2.600c-1 .6-1.500 1.200-1.500 2.200M12 17.700h.01"],
};

export const icon = (name, filled = false) => svg({ viewBox: "0 0 24 24", class: `icon${name === "next" ? " flips" : ""}`, fill: filled ? "currentColor" : "none",
  stroke: "currentColor", "stroke-width": "1.8", "stroke-linecap": "round", "stroke-linejoin": "round" }, ICONS[name].map((d) => ["path", { d }]));

/** The eight-pointed khatam star found in tilework: two squares, one turned 45 degrees. */
const starPoints = (radius) => Array.from({ length: 16 }, (_, i) => {
  const r = i % 2 ? (radius * Math.cos(Math.PI / 4)) / Math.cos(Math.PI / 8) : radius;
  const angle = (i * Math.PI) / 8 - Math.PI / 2;
  return `${(50 + r * Math.cos(angle)).toFixed(2)},${(50 + r * Math.sin(angle)).toFixed(2)}`;
}).join(" ");

export const seal = (status, size) => {
  const el = svg({ viewBox: "0 0 100 100", class: `seal seal-${status} seal-${size}` }, [["polygon", { points: starPoints(50) }]]);
  const mark = document.createElementNS(SVG, "g");
  mark.setAttribute("transform", "translate(26 26) scale(2)");
  for (const d of ICONS[status]) {
    const path = document.createElementNS(SVG, "path");
    path.setAttribute("d", d);
    mark.append(path);
  }
  el.append(mark);
  return el;
};

/** The app's logo: the star with a tick, inside scanning corners. It has no background, so it suits every theme. */
export const logo = () => svg({ viewBox: "0 0 100 100", class: "logo", fill: "none" }, [
  ["path", { d: "M12.200 28.300V12.200H28.300M71.700 12.200H87.800V28.300M87.800 71.700V87.800H71.700M28.300 87.800H12.200V71.700", stroke: "#fff", "stroke-width": "3.200", "stroke-linecap": "round", "stroke-linejoin": "round" }],
  ["polygon", { points: starPoints(30.3), fill: "#fff" }],
  ["path", { d: "M37.600 50.800 46.400 59.600 63 41.500", stroke: "#1c7143", "stroke-width": "6.400", "stroke-linecap": "round", "stroke-linejoin": "round" }],
]);

export const shutterStar = () => svg({ viewBox: "0 0 100 100", class: "shutter-star" }, [
  ["polygon", { points: starPoints(48), fill: "none", stroke: "currentColor", "stroke-width": "3.5" }],
  ["polygon", { points: starPoints(38), fill: "currentColor" }],
]);
