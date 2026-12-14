// Render the ZeroTrack lettering from the repository root with Node and Inkscape.
// Run: node scripts/wordmark.mjs | bash

import { mkdirSync, writeFileSync } from "node:fs";

const z = "M 0 0 L 53 0 C 64 0 66 7 58 16 L 5 74 C -3 83 -1 90 10 90 L 65 90";
const r = ["M 0 28 L 0 90", "M 0 58 C 0 37 13 26 33 27"];
const o = "M 29 27 C 48 27 58 40 58 59 C 58 78 48 91 29 91 C 10 91 0 78 0 59 C 0 40 10 27 29 27";
const letters = [
  [0, z],
  [89, "M 52 80 C 46 88 38 91 28 91 C 11 91 0 79 0 59 C 0 40 11 27 28 27 C 45 27 56 39 56 55 C 56 58 55 59 52 59 L 1 59"],
  [168, ...r],
  [211, o],
  [278, "M 0 0 L 68 0", "M 34 0 L 34 90"],
  [355, ...r],
  [398, o, "M 58 28 L 58 90"],
  [479, "M 52 40 C 46 30 40 27 29 27 C 10 27 0 41 0 59 C 0 77 10 91 29 91 C 40 91 46 88 52 78"],
  [553, "M 0 -2 L 0 90", "M 49 28 L 0 67", "M 21 50 L 52 90"]
];

// Sample each stroke at approximately equal arc lengths. The angle between
// nearby tangents estimates local curvature. Five units of smoothing keep
// straight-to-corner transitions legible at phone size.
function sample(d) {
  const tokens = d.split(" ");
  const point = () => [Number(tokens.shift()), Number(tokens.shift())];
  const points = [];
  while (tokens.length) {
    const op = tokens.shift();
    if (op === "M") { points.push(point()); continue; }
    const a = points.at(-1), b = point(), c = op === "C" ? point() : b;
    const end = op === "C" ? point() : b;
    for (let j = 1; j <= 300; j++) {
      const t = j / 300, u = 1 - t;
      const p = a.map((v,i) => op === "L" ? v*u+b[i]*t :
        v*u**3+3*b[i]*u*u*t+3*c[i]*u*t*t+end[i]*t**3);
      const prev = points.at(-1);
      if (Math.hypot(p[0]-prev[0],p[1]-prev[1]) >= 0.8) points.push(p);
    }
  }
  return points;
}
function color(points, i) {
  const closed = Math.hypot(...points.at(-1).map((v,j) => v-points[0][j])) < 1;
  const at = n => points[closed ? (n+points.length)%points.length : Math.min(points.length-1,Math.max(0,n))];
  const [x,y] = at(i), [a,b] = at(i-6), [c,d] = at(i+6);
  const chord = Math.hypot(a-c,b-d);
  const cross = Math.abs((x-a)*(d-y)-(y-b)*(c-x));
  const curvature = 2*cross / Math.max(0.001, Math.hypot(x-a,y-b)*Math.hypot(c-x,d-y)*chord);
  const stops = [[38,201,129],[186,215,83],[255,186,51],[255,100,48],[244,56,60]];
  const f = Math.min(3.999, curvature * 60);
  const k = Math.floor(f);
  return "rgb(" + stops[k].map((v,j) => Math.round(v+(stops[k+1][j]-v)*(f-k))).join(",") + ")";
}
function draw(icon) {
  const shapes = (icon ? letters.slice(0,1) : letters)
    .flatMap(([x,...ds]) => ds.map(d => ({x,d})));
  const rim = shapes.map(({x,d}) =>
    '<path transform="translate('+x+' 0)" d="'+d+'"/>').join("");
  const core = shapes.map(({x,d}) => {
    const ps = sample(d);
    const fmt = p => p.map(v => v.toFixed(2)).join(" ");
    return '<g transform="translate('+x+' 0)">' + ps.slice(1).map((p,i) =>
      '<path d="M '+fmt(ps[i])+' L '+fmt(p)+'" stroke="'+color(ps,i)+'"/>').join("")+"</g>";
  }).join("");
  const dims = icon ? 'width="1024" height="1024" viewBox="-42 -30 150 150"' :
    'width="1875" height="336" viewBox="-10 -11 625 112"';
  return '<svg xmlns="http://www.w3.org/2000/svg" '+dims+'>' +
    (icon ? '<rect x="-42" y="-30" width="150" height="150" fill="#101012"/>' : "") +
    '<g fill="none" stroke-linecap="round" stroke-linejoin="round">' +
    '<g stroke="#f5f5f6" stroke-width="'+(icon?16:14)+'">'+rim+'</g>' +
    '<g stroke-width="'+(icon?7:5.5)+'">'+core+'</g></g></svg>';
}
const dir = "iOS/ZeroTrack/Assets.xcassets";
mkdirSync(dir+"/Wordmark.imageset", {recursive:true});
mkdirSync("build", {recursive:true});
for (const [name,target] of [["Wordmark","Wordmark.imageset/Wordmark"],["Icon","AppIcon.appiconset/Zero"]]) {
  const svg = "build/"+name+".svg";
  writeFileSync(svg,draw(name==="Icon"));
  console.log("inkscape "+svg+" --export-filename="+dir+"/"+target+".png --export-png-color-mode="+(name==="Icon"?"RGB_8":"RGBA_8"));
}
