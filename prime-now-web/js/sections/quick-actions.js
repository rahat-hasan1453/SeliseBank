import { quickActions, services } from '../data.js';
import { icon } from '../lib/icons.js';

const PREVIEW = 3; // services shown as discs on the "More services" bar

export function quickActionsHTML() {
  return `
  <section aria-label="Quick actions">
    <div class="qa">
      ${quickActions.map(q => `
        <button class="qa__tile press" data-soon="${q.name}">
          <span class="qa__icon">${icon(q.icon, { size: 19, stroke: 2 })}</span>
          <span class="qa__label">${q.lines.join('<br>')}</span>
        </button>`).join('')}
    </div>
    <div class="more" data-more>
      <button class="more__bar" data-more-toggle aria-expanded="false" aria-controls="more-panel">
        <span class="more__title">More services</span>
        <span class="stack" aria-hidden="true">
          ${services.slice(0, PREVIEW).map(s => `<span style="--c:${s.color}">${icon(s.icon, { size: 15, stroke: 2.2 })}</span>`).join('')}
          <span class="stack__more">+${services.length - PREVIEW}</span>
        </span>
        <span class="more__chev">${icon('chevronDown', { size: 20, stroke: 2 })}</span>
      </button>
      <div class="more__panel" id="more-panel" role="region" aria-label="More services" inert>
        <div class="more__inner">
          <div class="more__grid">
            ${services.map((s, i) => `
              <button class="svc" style="--c:${s.color};--i:${i}" data-soon="${s.name}">
                <span class="svc__icon">${icon(s.icon, { size: 22 })}</span>
                <span>${s.lines.join('<br>')}</span>
              </button>`).join('')}
          </div>
        </div>
      </div>
    </div>
  </section>`;
}

export function mountQuickActions(root) {
  const more = root.querySelector('[data-more]');
  const toggle = more.querySelector('[data-more-toggle]');
  const panel = more.querySelector('.more__panel');
  toggle.addEventListener('click', () => {
    const open = !more.classList.contains('is-open');
    more.classList.toggle('is-open', open);
    toggle.setAttribute('aria-expanded', open);
    panel.inert = !open;
  });
}
