import { icon } from '../lib/icons.js';
import { esc } from '../lib/format.js';

export function subbarHTML(title, { right = '' } = {}) {
  return `
  <header class="subbar" data-subbar>
    <button class="icon-btn press" data-back aria-label="Back">${icon('chevronLeft', { size: 22, stroke: 2.2 })}</button>
    <h1 class="subbar__title">${esc(title)}</h1>
    <div>${right}</div>
  </header>`;
}
