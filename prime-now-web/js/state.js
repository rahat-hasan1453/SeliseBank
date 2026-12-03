// In-memory UI state shared across screens (resets on reload).
import { cards } from './data.js';

export const state = {
  showCardBalance: false,              // card balances are hidden by default
  walletOrder: cards.map(c => c.id),   // index 0 = front card in the holder
  activeAccount: 0,
  frozen: new Set(),
};

export const cardById = id => cards.find(c => c.id === id);
export const orderedCards = () => state.walletOrder.map(cardById);
