// Taka with South Asian (lakh) grouping: ৳2,18,820.30
const nf = new Intl.NumberFormat('en-IN', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

export const MASK = '••••••';
export const taka = n => `৳${nf.format(n)}`;
export const takaOrMask = (n, visible) => (visible ? taka(n) : `৳ ${MASK}`);
export function takaSplit(n) {
  const [int, dec] = nf.format(n).split('.');
  return { int, dec };
}

// "21053104004821" → "2105 3104 0048 21"
export const groupDigits = s => s.replace(/(\d{4})(?=\d)/g, '$1 ');

export function greeting(d = new Date()) {
  const h = d.getHours();
  if (h < 12) return 'Good Morning';
  if (h < 17) return 'Good Afternoon';
  return 'Good Evening';
}

const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
export const esc = s => String(s).replace(/[&<>"']/g, c => ESC[c]);
