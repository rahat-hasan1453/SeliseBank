import { icon } from '../lib/icons.js';

const MC = `<svg class="net-mc" viewBox="0 0 38 24" aria-label="Mastercard" role="img">
  <circle cx="13" cy="12" r="11" fill="#EB001B"/><circle cx="25" cy="12" r="11" fill="#F79E1B" fill-opacity=".9"/></svg>`;

const network = n => (n === 'visa' ? '<span class="net-visa" aria-label="Visa">VISA</span>' : MC);

export function cardFaceHTML(card, { frozen = false } = {}) {
  return `
  <div class="cardface theme-${card.theme}${frozen ? ' is-frozen' : ''}">
    <div class="cf">
      <div class="cf__head">
        <span class="cf__brand"><img src="assets/images/logo.png" alt="">Prime NOW <span class="cf__product">${card.product}</span></span>
        <span class="cf__kind">${card.kind.toLowerCase()}</span>
      </div>
      <span class="cf__chip" aria-hidden="true"></span>
      <span class="cf__nfc" aria-hidden="true">${icon('contactless', { size: '100%', stroke: 2 })}</span>
      ${frozen ? `<span class="cf__frozen">${icon('snowflake', { size: 12, stroke: 2.4 })}Frozen</span>` : ''}
      <span class="cf__number num">•••• ${card.last4}</span>
      <div class="cf__foot">
        <span class="cf__holder">${card.holder}</span>
        <span class="cf__exp"><small>Valid thru</small>${card.expiry}</span>
        ${network(card.network)}
      </div>
    </div>
  </div>`;
}
