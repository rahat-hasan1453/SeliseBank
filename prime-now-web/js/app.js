import { track, goBack } from './lib/nav.js';
import { comingSoon, closeSheet } from './lib/ui.js';

// Each screen module exports `render(root, params)` and may return a cleanup function.
const routes = [
  { path: /^\/$/, load: () => import('./screens/dashboard.js') },
  { path: /^\/cards$/, load: () => import('./screens/cards.js'), parent: '/' },
  { path: /^\/cards\/([\w-]+)$/, load: () => import('./screens/card-detail.js'), parent: '/cards' },
];

const root = document.getElementById('app');
const scrollPositions = new Map(); // path → scrollTop, restored when going back
let cleanup = null;
let parent = '/';
let currentPath = null;

async function navigate() {
  const path = location.hash.slice(1) || '/';
  let route, match;
  for (const r of routes) {
    match = path.match(r.path);
    if (match) { route = r; break; }
  }
  if (!route) { location.replace('#/'); return; }

  const screen = await route.load();
  if (currentPath) scrollPositions.set(currentPath, root.scrollTop);
  const isBack = track(path);
  currentPath = path;
  parent = route.parent ?? '/';
  closeSheet();
  cleanup?.();
  root.replaceChildren();
  root.scrollTop = 0;
  cleanup = screen.render(root, match.slice(1)) ?? null;
  if (isBack) root.scrollTop = scrollPositions.get(path) ?? 0;
}

// Shared click behaviours
document.addEventListener('click', e => {
  const back = e.target.closest('[data-back]');
  if (back) { goBack(parent); return; }
  const soon = e.target.closest('[data-soon]');
  if (soon) comingSoon(soon.dataset.soon);
});

window.addEventListener('hashchange', navigate);
navigate();
