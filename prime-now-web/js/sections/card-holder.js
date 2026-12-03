import { state, cardById } from '../state.js';
import { icon } from '../lib/icons.js';
import { takaOrMask } from '../lib/format.js';
import { haptic } from '../lib/ui.js';
import { cardFaceHTML } from '../components/card-face.js';
import { backSVG, pocketSVG } from '../lib/leather.js';

const MAX_IN_HOLDER = 4;
const PEEK = 30;      // keep in sync with --P in wallet.css
const LIFT_MS = 280;  // keep in sync with .hcard.is-lifting
const SETTLE_MS = 460;

const shownIds = () => state.walletOrder.slice(0, MAX_IN_HOLDER);

export function cardHolderHTML() {
  const ids = shownIds();
  return `
  <section class="cards-section" aria-labelledby="cards-title">
    <div class="section-head">
      <h2 class="section-title" id="cards-title">My Cards</h2>
      <a class="link-btn" href="#/cards">See all cards ${icon('arrowRight', { size: 16, stroke: 2.4 })}</a>
    </div>
    <div class="holder" data-holder style="--n:${ids.length}; --P:${PEEK}px">
      <div class="holder__back" data-back></div>
      ${ids.map(id => `<button class="hcard" data-card="${id}">${cardFaceHTML(cardById(id), { frozen: state.frozen.has(id) })}</button>`).join('')}
      <div class="holder__pocket">
        <div class="pocket__skin" data-skin></div>
        <div class="pocket__content">
          <div class="pocket__text">
            <p class="pocket__label">Total Balance</p>
            <p class="pocket__amount num" data-amount aria-live="polite"></p>
            <p class="pocket__card" data-which></p>
          </div>
          <div class="pocket__actions">
            <button class="glass-btn press" data-eye></button>
            <a class="glass-btn press" data-details>${icon('arrowUpRight', { size: 22, stroke: 2 })}</a>
          </div>
        </div>
      </div>
    </div>
  </section>`;
}

export function mountCardHolder(root) {
  const holder = root.querySelector('[data-holder]');
  const back = holder.querySelector('[data-back]');
  const skin = holder.querySelector('[data-skin]');
  const amount = holder.querySelector('[data-amount]');
  const which = holder.querySelector('[data-which]');
  const eye = holder.querySelector('[data-eye]');
  const details = holder.querySelector('[data-details]');
  const cardEls = new Map([...holder.querySelectorAll('[data-card]')].map(el => [el.dataset.card, el]));
  let busy = false;

  // Leather is drawn at the real pixel size so curves and stitching never stretch.
  const drawLeather = () => {
    back.innerHTML = backSVG(back.clientWidth, back.clientHeight);
    skin.innerHTML = pocketSVG(skin.clientWidth, skin.clientHeight);
  };
  const ro = new ResizeObserver(drawLeather);
  ro.observe(holder);
  drawLeather();

  function layout() {
    const ids = shownIds();
    ids.forEach((id, slot) => {
      const el = cardEls.get(id);
      const card = cardById(id);
      el.style.setProperty('--y', `${(ids.length - 1 - slot) * PEEK}px`);
      el.style.zIndex = String(10 - slot);
      el.classList.toggle('is-front', slot === 0);
      el.setAttribute('aria-label', slot === 0 ? `${card.name}, in front. Open card details` : `Bring ${card.name} to the front`);
    });
  }

  function renderPocket() {
    const card = cardById(state.walletOrder[0]);
    const visible = state.showCardBalance;
    amount.textContent = takaOrMask(card.balance, visible);
    amount.classList.toggle('is-masked', !visible);
    which.innerHTML = `<span class="pocket__swatch theme-${card.theme}"></span>${card.name} · •• ${card.last4}`;
    eye.innerHTML = icon(visible ? 'eyeOff' : 'eye', { size: 22, stroke: 1.9 });
    eye.setAttribute('aria-pressed', String(visible));
    eye.setAttribute('aria-label', visible ? 'Hide balance' : 'Show balance');
    details.href = `#/cards/${card.id}`;
    details.setAttribute('aria-label', `${card.name} details`);
  }

  function swapPocket(update) {
    amount.classList.add('is-swapping');
    which.classList.add('is-swapping');
    setTimeout(() => {
      update?.();
      renderPocket();
      amount.classList.remove('is-swapping');
      which.classList.remove('is-swapping');
    }, 180);
  }

  // Pull the tapped card up out of the pocket, then slide it back in at the front.
  function bringToFront(id) {
    if (busy) return;
    busy = true;
    haptic(10);
    const el = cardEls.get(id);
    el.classList.add('is-lifting');
    swapPocket();
    setTimeout(() => {
      const order = state.walletOrder;
      order.splice(order.indexOf(id), 1);
      order.unshift(id);
      layout();
      el.classList.remove('is-lifting');
      renderPocket();
      setTimeout(() => { busy = false; }, SETTLE_MS);
    }, LIFT_MS);
  }

  cardEls.forEach((el, id) => el.addEventListener('click', () => {
    if (state.walletOrder[0] === id) location.hash = `#/cards/${id}`;
    else bringToFront(id);
  }));

  eye.addEventListener('click', () => {
    haptic(6);
    swapPocket(() => { state.showCardBalance = !state.showCardBalance; });
  });

  layout();
  renderPocket();
  return () => ro.disconnect();
}
