import { state, orderedCards } from '../state.js';
import { icon } from '../lib/icons.js';
import { takaOrMask } from '../lib/format.js';
import { frostOnScroll, haptic } from '../lib/ui.js';
import { cardFaceHTML } from '../components/card-face.js';
import { subbarHTML } from '../components/subbar.js';

export function render(root) {
  const cards = orderedCards();
  const total = cards.reduce((sum, c) => sum + c.balance, 0);

  root.innerHTML = `
    <div class="screen">
      ${subbarHTML('My Cards', { right: `<button class="icon-btn press" data-soon="Add a new card" aria-label="Add a card">${icon('plus', { size: 22, stroke: 2 })}</button>` })}
      <div class="page">
        <section class="widget total-card">
          <div>
            <p class="total-card__label">Total balance · ${cards.length} cards</p>
            <p class="total-card__amount num" data-total aria-live="polite"></p>
          </div>
          <button class="eye-btn press" data-eye></button>
        </section>
        <ul class="card-list" aria-label="Your cards">
          ${cards.map(c => `
            <li>
              <a class="widget card-item press" href="#/cards/${c.id}" aria-label="${c.name}, ${c.kind} card ending ${c.last4}">
                ${cardFaceHTML(c, { frozen: state.frozen.has(c.id) })}
                <div class="card-item__meta">
                  <div class="card-item__info">
                    <p class="card-item__name">${c.name}</p>
                    <p class="card-item__sub">${c.kind} · •• ${c.last4}</p>
                  </div>
                  <p class="card-item__bal num" data-bal="${c.id}"></p>
                  <span class="card-item__chev">${icon('chevronRight', { size: 20, stroke: 2 })}</span>
                </div>
              </a>
            </li>`).join('')}
        </ul>
      </div>
    </div>`;

  const eye = root.querySelector('[data-eye]');
  const totalEl = root.querySelector('[data-total]');

  function paint() {
    const v = state.showCardBalance;
    totalEl.textContent = takaOrMask(total, v);
    totalEl.classList.toggle('is-masked', !v);
    cards.forEach(c => {
      const el = root.querySelector(`[data-bal="${c.id}"]`);
      el.textContent = takaOrMask(c.balance, v);
      el.classList.toggle('is-masked', !v);
    });
    eye.innerHTML = icon(v ? 'eyeOff' : 'eye', { size: 21, stroke: 1.9 });
    eye.setAttribute('aria-pressed', String(v));
    eye.setAttribute('aria-label', v ? 'Hide balances' : 'Show balances');
  }

  eye.addEventListener('click', () => {
    haptic(6);
    state.showCardBalance = !state.showCardBalance;
    paint();
  });

  paint();
  return frostOnScroll(root, root.querySelector('[data-subbar]'));
}
