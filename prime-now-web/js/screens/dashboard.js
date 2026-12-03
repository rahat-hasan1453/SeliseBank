import { topbarHTML } from '../sections/topbar.js';
import { accountsHTML, mountAccounts } from '../sections/accounts.js';
import { quickActionsHTML, mountQuickActions } from '../sections/quick-actions.js';
import { cardHolderHTML, mountCardHolder } from '../sections/card-holder.js';
import { frostOnScroll } from '../lib/ui.js';

export function render(root) {
  root.innerHTML = `
    <div class="screen">
      ${topbarHTML()}
      <div class="page">
        ${accountsHTML()}
        ${quickActionsHTML()}
        ${cardHolderHTML()}
      </div>
    </div>`;

  const cleanups = [
    frostOnScroll(root, root.querySelector('[data-topbar]')),
    mountCardHolder(root),
  ];
  mountAccounts(root);
  mountQuickActions(root);
  return () => cleanups.forEach(fn => fn?.());
}
