import 'transfer_data.dart' show bkash, digitsOf, isOwnBank, nagad, ownBank, primeNow;

/// Who holds an account: the name on the bank's (or wallet's) record, and
/// what the app's people call them ("Ammu").
typedef AccountHolder = ({String name, String bank, List<String> aka});

/// Every account number the mock data uses, each with exactly one holder.
/// Mocked until the account lookup API: the Bennys, favourites, recents,
/// Add Money sources, transactions and scheduled payments all agree with it.
const accountDirectory = <String, AccountHolder>{
  // You.
  '290122309621': (name: 'MARIAH KHATUN', bank: primeNow, aka: ['Mariah Khatun']),
  '2118214035267': (name: 'MARIAH KHATUN', bank: ownBank, aka: ['Mariah Khatun']),
  // My Bennys.
  '2901229004219': (name: 'FARHAN KABIR', bank: primeNow, aka: ['Farhan Kabir']),
  '1501103734105001': (name: 'FARHAN KABIR', bank: 'BRAC Bank', aka: ['Farhan Kabir']),
  '01711223344': (name: 'FARHAN KABIR', bank: bkash, aka: ['Farhan Kabir']),
  '01899887766': (name: 'SUMAIYA RAHMAN', bank: bkash, aka: ['Sumaiya Rahman']),
  '01922345566': (name: 'NABILA ISLAM', bank: bkash, aka: ['Nabila Islam']),
  '01711990011': (name: 'MD. ABDUR RAHMAN', bank: 'Grameenphone', aka: ['Abbu']),
  // Favourites.
  '29012230004410': (name: 'RAFI HASAN', bank: ownBank, aka: ['Rafi Hasan']),
  '15010099882231': (name: 'MITU AKTER', bank: 'BRAC Bank', aka: ['Mitu Akter']),
  '29012230007788': (name: 'SOHEL RANA', bank: ownBank, aka: ['Sohel Rana']),
  '10470012345566': (name: 'NABILA ISLAM', bank: 'City Bank', aka: ['Nabila Islam']),
  '20501020334455': (name: 'ARIF KHAN', bank: 'Dutch-Bangla Bank', aka: ['Arif Khan']),
  '29012230001122': (name: 'TANIA SULTANA', bank: ownBank, aka: ['Tania Sultana']),
  '01713556600': (name: 'AMENA BEGUM', bank: bkash, aka: ['Ammu']),
  '01819556677': (name: 'RUBEL MIA', bank: nagad, aka: ['Rubel Mia']),
  // Deepto: one person saved twice in My Bennys ("Deepto", "Deepto Office").
  '01718090090': (name: 'DEEPTO SARKAR', bank: bkash, aka: ['Deepto', 'Deepto Office', 'Deepto Sarkar']),
  '01689450500': (name: 'DEEPTO SARKAR', bank: bkash, aka: ['Deepto', 'Deepto Sarkar']),
  '2118214039021': (name: 'DEEPTO SARKAR', bank: ownBank, aka: ['Deepto', 'Deepto Sarkar']),
  '104106001234': (name: 'DEEPTO SARKAR', bank: 'Eastern Bank', aka: ['Deepto', 'Deepto Office', 'Deepto Sarkar']),
  // Recent.
  '20501020119621': (name: 'KARIM UDDIN', bank: 'Dutch-Bangla Bank', aka: ['Karim Uddin']),
  '29012230008812': (name: 'JOY DAS', bank: ownBank, aka: ['Joy Das']),
  '15010099004410': (name: 'SHAPLA BEGUM', bank: 'BRAC Bank', aka: ['Shapla Begum']),
  '10470012347731': (name: 'MAHIN CHOWDHURY', bank: 'City Bank', aka: ['Mahin Chowdhury']),
  '01911334455': (name: 'SHUVO AHMED', bank: bkash, aka: ['Shuvo Ahmed']),
  '01612778899': (name: 'NASRIN SULTANA', bank: nagad, aka: ['Nasrin Sultana']),
  // Transactions.
  '1502231107720': (name: 'NUSRAT JAHAN', bank: 'BRAC Bank', aka: []),
  '1102231105678': (name: 'SOPHIA RAHMAN', bank: ownBank, aka: ['Sophia', 'Sophia Rahman']),
  '2118214066304': (name: 'MD. SHAFAYAT ISLAM', bank: ownBank, aka: []),
  '01911452231': (name: 'RAFIQ HASAN', bank: bkash, aka: []),
  '01815563307': (name: 'TANVIR AHMED', bank: nagad, aka: []),
  '2201190554475': (name: 'FAIROJE AKTER', bank: 'Eastern Bank', aka: []),
  '1801223011180': (name: 'SADIA RAHMAN', bank: 'Pubali Bank', aka: []),
  // Scheduled payments.
  '1101005678': (name: 'SOPHIA RAHMAN', bank: 'City Bank', aka: ['Sophia', 'Sophia Rahman']),
  '01812000502': (name: 'RINA AKTER', bank: bkash, aka: []),
  '2101447781': (name: 'NABIL HASAN', bank: ownBank, aka: []),
  '01711000167': (name: 'ARSHAD HOSSAIN', bank: bkash, aka: ['Arshad']),
  '1501203310': (name: 'NADIA ISLAM', bank: 'BRAC Bank', aka: []),
  '2101004402': (name: 'AMENA BEGUM', bank: ownBank, aka: ['Ammu']),
  '2101000120': (name: 'KARIM UDDIN', bank: ownBank, aka: []),
  '1101009012': (name: 'FITZONE GYM LTD', bank: 'City Bank', aka: ['FitZone Gym']),
  // The scanner's sample QR.
  '2901223005551': (name: 'MD. RAFIQUL HASAN', bank: ownBank, aka: []),
  // Lookup only.
  '2901223000441': (name: 'NADIA ISLAM', bank: primeNow, aka: []),
};

/// Names an unknown number comes back with: nobody the app's people use, so
/// testers can type any number and see a plausible holder.
const _pool = ['NAZMUL HUDA', 'SHIRIN SULTANA', 'KAMRUL HASSAN', 'LAILA ARJUMAND', 'RIPON MIAH'];

/// Whether Prime NOW can find an account by its holder's mobile number. The
/// channel question offers "Prime NOW account · Linked to this mobile" only
/// when it does, and only for a match. Mocked until the bank has the lookup.
const primeNowByMobile = true;

/// Mobile numbers linked to a Prime NOW account (mock).
const _linkedMobiles = {'01711223344': '2901229004219'};

/// The Prime NOW account linked to [mobile], if the lookup is on and finds one.
String? primeNowFor(String mobile) => primeNowByMobile ? _linkedMobiles[mobile] : null;

/// The holder of [account], as the bank or wallet would answer. A known
/// number returns its holder; an unknown one a steady name from a pool,
/// except a Prime NOW / Prime Bank number ending in 1110, which isn't
/// anyone's (demo only: the "No Prime NOW account found" case). Null: not found.
String? accountHolder(String account, String bank) {
  final d = digitsOf(account);
  if (accountDirectory[d] case final h?) return h.name;
  if (isOwnBank(bank) && d.endsWith('1110')) return null;
  return _pool[d.codeUnits.fold(0, (a, c) => (a * 31 + c) % 1000003) % _pool.length];
}
