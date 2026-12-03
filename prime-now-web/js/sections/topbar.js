import { user } from '../data.js';
import { icon } from '../lib/icons.js';
import { esc, greeting } from '../lib/format.js';

export function topbarHTML() {
  return `
  <header class="topbar" data-topbar>
    <button class="topbar__profile press" data-soon="Profile" aria-label="Open profile, ${esc(user.name)}">
      <img class="avatar" src="${user.photo}" alt="" width="46" height="46">
      <span class="topbar__text">
        <span class="topbar__greet">${greeting()}</span>
        <span class="topbar__name">${esc(user.name)}</span>
      </span>
    </button>
    <div class="topbar__actions">
      <button class="icon-btn press" data-soon="Search" aria-label="Search">${icon('search')}</button>
      <button class="icon-btn press" data-soon="Notifications" aria-label="Notifications, ${user.unread} unread">
        ${icon('bell')}${user.unread ? '<span class="badge-dot"></span>' : ''}
      </button>
    </div>
  </header>`;
}
