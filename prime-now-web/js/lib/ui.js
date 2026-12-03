import { esc } from './format.js';

/* Toast */
let toastTimer;
export function toast(message) {
  const root = document.getElementById('toast');
  root.innerHTML = `<div class="toast">${esc(message)}</div>`;
  const el = root.firstElementChild;
  requestAnimationFrame(() => requestAnimationFrame(() => el.classList.add('is-shown')));
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => el.classList.remove('is-shown'), 2200);
}
export const comingSoon = name => toast(`${name} is coming soon`);

export function haptic(ms = 8) {
  try { navigator.vibrate?.(ms); } catch { /* not supported */ }
}

/* Sticky bar gets a frosted background once the page scrolls */
export function frostOnScroll(scroller, bar) {
  const update = () => bar.classList.toggle('is-scrolled', scroller.scrollTop > 4);
  scroller.addEventListener('scroll', update, { passive: true });
  update();
  return () => scroller.removeEventListener('scroll', update);
}

/* Bottom sheet */
let closeCurrent = null;
export function openSheet({ title, body, onMount }) {
  closeCurrent?.(true);
  const overlay = document.getElementById('overlay');
  const opener = document.activeElement;
  overlay.innerHTML = `
    <div class="sheet-backdrop" data-sheet-close></div>
    <div class="sheet" role="dialog" aria-modal="true" aria-label="${esc(title)}" tabindex="-1">
      <div class="sheet__grab" aria-hidden="true"></div>
      <h2 class="sheet__title">${esc(title)}</h2>
      <div class="sheet__body">${body}</div>
    </div>`;
  const sheet = overlay.querySelector('.sheet');
  const onKey = e => { if (e.key === 'Escape') close(); };

  function close(immediate = false) {
    document.removeEventListener('keydown', onKey);
    overlay.classList.remove('is-open');
    closeCurrent = null;
    const clear = () => { if (!overlay.classList.contains('is-open')) overlay.replaceChildren(); };
    immediate ? clear() : setTimeout(clear, 400);
    opener?.focus?.({ preventScroll: true });
  }

  overlay.querySelector('[data-sheet-close]').addEventListener('click', () => close());
  document.addEventListener('keydown', onKey);
  closeCurrent = close;
  onMount?.(sheet, close);
  requestAnimationFrame(() => requestAnimationFrame(() => {
    overlay.classList.add('is-open');
    sheet.focus({ preventScroll: true });
  }));
  return close;
}
export const closeSheet = () => closeCurrent?.(true);
