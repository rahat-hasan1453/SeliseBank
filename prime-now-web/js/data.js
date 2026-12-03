// Demo data. Replace with API calls later.
export const user = {
  name: 'Mitu Akter',
  photo: 'assets/images/profile.jpg',
  unread: 3,
};

export const accounts = [
  { id: 'sav', type: 'Savings Account', number: '21053104004821', balance: 218820.30,
    tag: 'Primary', badge: '৳12,450 this month', badgeIcon: 'trendingUp', theme: 'iris' },
  { id: 'cur', type: 'Current Account', number: '21051108007315', balance: 482150.00,
    tag: 'Banani Branch', badge: '৳38,200 this month', badgeIcon: 'trendingUp', theme: 'mint' },
  { id: 'fdr', type: 'Fixed Deposit', number: '21057702001198', balance: 1000000.00,
    tag: 'Matures Mar 2027', badge: '8.50% p.a.', badgeIcon: 'percent', theme: 'peach' },
];

export const cards = [
  { id: 'platinum', name: 'Visa Platinum', product: 'Platinum', kind: 'Debit', network: 'visa',
    last4: '4821', balance: 193176.69, theme: 'sapphire', holder: 'MITU AKTER', expiry: '08/29',
    linked: 'Savings •• 4821' },
  { id: 'world', name: 'Mastercard World', product: 'World', kind: 'Credit', network: 'mastercard',
    last4: '7730', balance: 250000.00, limit: 300000, theme: 'noir', holder: 'MITU AKTER', expiry: '11/28',
    linked: 'Credit line' },
  { id: 'virtual', name: 'Virtual Card', product: 'Virtual', kind: 'Debit', network: 'visa',
    last4: '1094', balance: 15450.50, theme: 'rose', holder: 'MITU AKTER', expiry: '02/27',
    linked: 'Current •• 7315' },
  { id: 'travel', name: 'Travel Prepaid', product: 'Travel', kind: 'Prepaid', network: 'mastercard',
    last4: '5562', balance: 42000.00, theme: 'emerald', holder: 'MITU AKTER', expiry: '06/30',
    linked: 'Prepaid wallet' },
];

export const quickActions = [
  { id: 'fund', name: 'Fund Transfer', lines: ['Fund', 'Transfer'], icon: 'transfer' },
  { id: 'wallet', name: 'Wallet Transfer', lines: ['Wallet', 'Transfer'], icon: 'wallet' },
  { id: 'recharge', name: 'Mobile Recharge', lines: ['Mobile', 'Recharge'], icon: 'recharge' },
];

export const services = [
  { id: 'utility', name: 'Utility Bill', lines: ['Utility', 'Bill'], icon: 'receipt', color: '#12A594' },
  { id: 'cardpay', name: 'Card Payment', lines: ['Card', 'Payment'], icon: 'creditCard', color: '#3E63DD' },
  { id: 'electricity', name: 'Electricity', lines: ['Electricity'], icon: 'zap', color: '#E79D13' },
  { id: 'internet', name: 'Internet', lines: ['Internet'], icon: 'wifi', color: '#8E4EC6' },
  { id: 'gas', name: 'Gas Bill', lines: ['Gas', 'Bill'], icon: 'flame', color: '#E5484D' },
  { id: 'water', name: 'Water Bill', lines: ['Water', 'Bill'], icon: 'droplet', color: '#0090FF' },
  { id: 'education', name: 'Education Fee', lines: ['Education', 'Fee'], icon: 'cap', color: '#5B5BD6' },
  { id: 'insurance', name: 'Insurance', lines: ['Insurance'], icon: 'shield', color: '#30A46C' },
];
