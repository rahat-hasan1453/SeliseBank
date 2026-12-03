import { accounts } from '../data.js';
import { state } from '../state.js';
import { icon } from '../lib/icons.js';
import { groupDigits, takaSplit, taka } from '../lib/format.js';
import { toast, haptic, openSheet } from '../lib/ui.js';

const GAP = 8; // matches .accounts__track gap

function slide(a, i) {
  const { int, dec } = takaSplit(a.balance);
  return `
    <article class="acct acct--${a.theme}" aria-roledescription="slide" aria-label="${a.type}, ${i + 1} of ${accounts.length}">
      <div class="acct__bg" aria-hidden="true"></div>
      <div class="acct__top">
        <div>
          <p class="acct__type">${a.type}</p>
          <p class="acct__no num">${groupDigits(a.number)}</p>
        </div>
        <button class="acct__copy press" data-copy="${a.number}" aria-label="Copy account number">${icon('copy', { size: 24, stroke: 1.7 })}</button>
      </div>
      <p class="acct__label">Available balance</p>
      <p class="acct__balance num"><span class="cur">৳</span>${int}<span class="dec">.${dec}</span></p>
      <div class="acct__foot">
        <span class="tag">${a.tag}</span>
        <span class="pill-pos">${icon(a.badgeIcon, { size: 14, stroke: 2.4 })}${a.badge}</span>
      </div>
    </article>`;
}

export function accountsHTML() {
  return `
  <section aria-label="Your accounts">
    <div class="widget accounts">
      <div class="accounts__track" data-track tabindex="0" aria-roledescription="carousel" aria-label="Accounts. Swipe to switch.">
        ${accounts.map(slide).join('')}
      </div>
      <div class="accounts__bar">
        <div class="dots" aria-hidden="true">
          ${accounts.map((_, i) => `<span class="dot${i === state.activeAccount ? ' is-active' : ''}"></span>`).join('')}
        </div>
        <button class="accounts__switch press" data-switch aria-haspopup="dialog">
          All accounts ${icon('chevronDown', { size: 16, stroke: 2.4 })}
        </button>
      </div>
    </div>
  </section>`;
}

export function mountAccounts(root) {
  const track = root.querySelector('[data-track]');
  const dots = [...root.querySelectorAll('.dots .dot')];
  const step = () => track.clientWidth + GAP;
  let current = state.activeAccount;

  const goTo = (i, smooth = true) => track.scrollTo({ left: i * step(), behavior: smooth ? 'smooth' : 'auto' });
  if (current) goTo(current, false);

  track.addEventListener('scroll', () => {
    const i = Math.round(track.scrollLeft / step());
    if (i === current || i < 0 || i >= accounts.length) return;
    current = state.activeAccount = i;
    dots.forEach((d, k) => d.classList.toggle('is-active', k === i));
    haptic(6);
  }, { passive: true });

  track.addEventListener('keydown', e => {
    if (e.key === 'ArrowRight') goTo(Math.min(current + 1, accounts.length - 1));
    if (e.key === 'ArrowLeft') goTo(Math.max(current - 1, 0));
  });

  root.querySelectorAll('[data-copy]').forEach(btn => btn.addEventListener('click', async () => {
    try {
      await navigator.clipboard.writeText(btn.dataset.copy);
      toast('Account number copied');
    } catch {
      toast('Couldn’t copy the account number');
    }
  }));

  root.querySelector('[data-switch]').addEventListener('click', () => openSheet({
    title: 'Your accounts',
    body: `<div class="acct-list">${accounts.map((a, i) => `
      <button class="acct-row press acct--${a.theme}${i === current ? ' is-active' : ''}" data-pick="${i}">
        <span class="acct-row__swatch" aria-hidden="true"></span>
        <span class="acct-row__main">
          <span class="acct-row__name" style="display:block">${a.type}</span>
          <span class="acct-row__no num">A/C •• ${a.number.slice(-4)}</span>
        </span>
        <span class="acct-row__amt num">${taka(a.balance)}</span>
        <span class="acct-row__check">${i === current ? icon('check', { size: 20, stroke: 2.4 }) : ''}</span>
      </button>`).join('')}</div>`,
    onMount(sheet, close) {
      sheet.querySelectorAll('[data-pick]').forEach(b => b.addEventListener('click', () => {
        close();
        goTo(Number(b.dataset.pick));
      }));
    },
  }));
}
