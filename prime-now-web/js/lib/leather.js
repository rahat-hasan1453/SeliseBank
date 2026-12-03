// Leather grain: fractal noise lit from the top-left, tiled seamlessly.
// Multiply it over a brown fill to get pebbled leather.
const tile = `<svg xmlns="http://www.w3.org/2000/svg" width="180" height="180">
<filter id="f" x="0" y="0" width="100%" height="100%">
<feTurbulence type="fractalNoise" baseFrequency=".8" numOctaves="3" seed="4" stitchTiles="stitch"/>
<feDiffuseLighting surfaceScale="1.5" lighting-color="#fff"><feDistantLight azimuth="225" elevation="58"/></feDiffuseLighting>
</filter><rect width="100%" height="100%" filter="url(#f)"/></svg>`;

const GRAIN = `data:image/svg+xml,${encodeURIComponent(tile)}`;

const defs = (id, top, bottom) => `
  <linearGradient id="${id}-base" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="${top}"/><stop offset="1" stop-color="${bottom}"/>
  </linearGradient>
  <radialGradient id="${id}-sheen" cx=".22" cy="0" r="1">
    <stop offset="0" stop-color="#FFD9B8" stop-opacity=".18"/><stop offset=".6" stop-color="#FFD9B8" stop-opacity="0"/>
  </radialGradient>
  <pattern id="${id}-grain" patternUnits="userSpaceOnUse" width="180" height="180">
    <image href="${GRAIN}" width="180" height="180"/>
  </pattern>`;

const fill = (id, w, h) => `
  <rect width="${w}" height="${h}" fill="url(#${id}-base)"/>
  <rect width="${w}" height="${h}" fill="url(#${id}-grain)" style="mix-blend-mode:multiply"/>
  <rect width="${w}" height="${h}" fill="url(#${id}-sheen)"/>`;

const stitches = d => `
  <path d="${d}" transform="translate(0 1)" fill="none" stroke="#1C0E05" stroke-opacity=".5" stroke-width="1.7" stroke-dasharray="6 4" stroke-linecap="round"/>
  <path d="${d}" fill="none" stroke="#E8C7A1" stroke-opacity=".78" stroke-width="1.4" stroke-dasharray="6 4" stroke-linecap="round"/>`;

/** Rear panel of the holder: a rounded rectangle, w × h. */
export function backSVG(w, h, r = 28) {
  const s = 9;
  const stitch = `M ${s} ${r} Q ${s} ${s} ${r} ${s} L ${w - r} ${s} Q ${w - s} ${s} ${w - s} ${r} L ${w - s} ${h - r} Q ${w - s} ${h - s} ${w - r} ${h - s} L ${r} ${h - s} Q ${s} ${h - s} ${s} ${h - r} Z`;
  return `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" aria-hidden="true">
    <defs>${defs('lb', '#5E3D28', '#3F271A')}
      <clipPath id="lb-clip"><rect width="${w}" height="${h}" rx="${r}"/></clipPath></defs>
    <g clip-path="url(#lb-clip)">${fill('lb', w, h)}</g>
    ${stitches(stitch)}
  </svg>`;
}

/** Front pocket: curved "smile" opening at the top, rounded bottom corners. */
export function pocketSVG(w, h, r = 28) {
  const y0 = 2, dip = 22, k = (dip * 4) / 3, s = 9;
  const edge = `M 0 ${y0} C ${w * 0.25} ${y0 + k} ${w * 0.75} ${y0 + k} ${w} ${y0}`;
  const shape = `${edge} L ${w} ${h - r} Q ${w} ${h} ${w - r} ${h} L ${r} ${h} Q 0 ${h} 0 ${h - r} Z`;
  const stitch = `M ${s} ${y0 + s + 1} C ${w * 0.25} ${y0 + s + k} ${w * 0.75} ${y0 + s + k} ${w - s} ${y0 + s + 1} L ${w - s} ${h - r} Q ${w - s} ${h - s} ${w - r} ${h - s} L ${r} ${h - s} Q ${s} ${h - s} ${s} ${h - r} Z`;
  return `<svg width="${w}" height="${h}" viewBox="0 0 ${w} ${h}" aria-hidden="true">
    <defs>${defs('lp', '#7B5139', '#5A3925')}
      <clipPath id="lp-clip"><path d="${shape}"/></clipPath></defs>
    <g clip-path="url(#lp-clip)">
      ${fill('lp', w, h)}
      <path d="${edge}" transform="translate(0 4)" fill="none" stroke="#FFDDBF" stroke-opacity=".2" stroke-width="1.5"/>
    </g>
    <path d="${edge}" fill="none" stroke="#2A170B" stroke-opacity=".75" stroke-width="2.5"/>
    ${stitches(stitch)}
  </svg>`;
}
