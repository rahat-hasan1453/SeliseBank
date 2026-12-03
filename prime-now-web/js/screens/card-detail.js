import { state, cardById } from '../state.js';
import { icon } from '../lib/icons.js';
import { takaOrMask, taka } from '../lib/format.js';
import { frostOnScroll, haptic, toast } from '../lib/ui.js';
import { cardFaceHTML } from '../components/card-face.js';
import { subbarHTML } from '../components/subbar.js';

export function render(root, [id]) {
  const card = cardById(id);
  if (!card) { location.replace('#/cards'); return; }
  const isCredit = card.kind === 'Credit';

  root.innerHTML = `
    <div class="screen">
      ${subbarHTML(card.name)}
      <div class="page">
        <div class="detail-hero" data-hero></div>

        <section class="widget bal-card">
          <div class="bal-card__row">
            <div>
              <p class="bal-card__label">${isCredit ? 'Available limit' : 'Total Balance'}</p>
              <p class="bal-card__amount num" data-amount aria-live="polite"></p>
            </div>
            <button class="eye-btn press" data-eye></button>
          </div>
          ${isCredit ? `
          <div class="limit">
            <div class="limit__bar"><div class="limit__fill" style="width:${((card.limit - card.balance) / card.limit) * 100}%"></div></div>
            <div class="limit__legend num"><span data-used></span><span data-limit></span></div>
          </div>` : ''}
        </section>

        <section class="card-actions" aria-label="Card actions">
          <button class="qa__tile press" data-freeze></button>
          <button class="qa__tile press" data-soon="Card limits"><span class="qa__icon">${icon('sliders', { size: 18, stroke: 2 })}</span><span class="qa__label">Limits</span></button>
          <button class="qa__tile press" data-soon="Change PIN"><span class="qa__icon">${icon('lock', { size: 18, stroke: 2 })}</span><span class="qa__label">Change PIN</span></button>
          <button class="qa__tile press" data-soon="Card statement"><span class="qa__icon">${icon('fileText', { size: 18, stroke: 2 })}</span><span class="qa__label">Statement</span></button>
        </section>

        <section class="widget info-list" aria-label="Card information">
          <dl>
            <div class="info-row"><dt>Card number</dt><dd class="num">•••• •••• •••• ${card.last4}</dd></div>
            <div class="info-row"><dt>Card holder</dt><dd>${card.holder}</dd></div>
            <div class="info-row"><dt>Valid thru</dt><dd class="num">${card.expiry}</dd></div>
            <div class="info-row"><dt>Type</dt><dd>${card.kind} · ${card.network === 'visa' ? 'Visa' : 'Mastercard'}</dd></div>
            <div class="info-row"><dt>Linked to</dt><dd>${card.linked}</dd></div>
            <div class="info-row"><dt>Status</dt><dd data-status></dd></div>
          </dl>
        </section>
      </div>
    </div>`;

  const hero = root.querySelector('[data-hero]');
  const amount = root.querySelector('[data-amount]');
  const eye = root.querySelector('[data-eye]');
  const freeze = root.querySelector('[data-freeze]');
  const status = root.querySelector('[data-status]');

  function paint() {
    const v = state.showCardBalance;
    const frozen = state.frozen.has(card.id);
    hero.innerHTML = cardFaceHTML(card, { frozen });
    amount.textContent = takaOrMask(card.balance, v);
    amount.classList.toggle('is-masked', !v);
    eye.innerHTML = icon(v ? 'eyeOff' : 'eye', { size: 21, stroke: 1.9 });
    eye.setAttribute('aria-pressed', String(v));
    eye.setAttribute('aria-label', v ? 'Hide balance' : 'Show balance');
    if (isCredit) {
      root.querySelector('[data-used]').textContent = `Used ${v ? taka(card.limit - card.balance) : '৳ ••••'}`;
      root.querySelector('[data-limit]').textContent = `Limit ${v ? taka(card.limit) : '৳ ••••'}`;
    }
    freeze.classList.toggle('is-on', frozen);
    freeze.setAttribute('aria-pressed', String(frozen));
    freeze.innerHTML = `<span class="qa__icon">${icon('snowflake', { size: 18, stroke: 2 })}</span><span class="qa__label">${frozen ? 'Unfreeze' : 'Freeze'}</span>`;
    status.innerHTML = `<span class="status${frozen ? ' is-frozen' : ''}">${frozen ? 'Frozen' : 'Active'}</span>`;
  }

  eye.addEventListener('click', () => {
    haptic(6);
    state.showCardBalance = !state.showCardBalance;
    paint();
  });

  freeze.addEventListener('click', () => {
    haptic(12);
    const frozen = !state.frozen.has(card.id);
    frozen ? state.frozen.add(card.id) : state.frozen.delete(card.id);
    paint();
    toast(frozen ? `${card.name} is frozen` : `${card.name} is active again`);
  });

  paint();
  return frostOnScroll(root, root.querySelector('[data-subbar]'));
}
