import type { Shot } from '../types.ts'

// The Shopify app's own pages (shots/shops/shopify): run without a shop at Shopify, for the
// invented shop "demo-salonas" connected with the demo key. {token} is the whole query the app
// expects from the Shopify administration (run.ts). The pages are in Lithuanian in both runs: the
// app has no English yet.
const at = (path: string) => `${path}?{token}`
const part = (n: number) => `s-page > div:nth-child(${n})`
const viewport: [number, number] = [1180, 900]

const shots: Shot[] = [
  {
    id: 'shopify-suvestine',
    app: 'shopify-admin',
    url: at('/app'),
    ready: `${part(2)} h2`,
    viewport,
    alt: 'Programėlės puslapis „Suvestinė“: ryšio statusas „Prisijungta“, nuorodos į kitus puslapius ir pasirinktos kortelės taisyklės.',
    clip: part(1),
    clipTo: part(2),
    pad: 12,
    marks: [
      { n: 1, target: part(1), label: 'Ryšio statusas', text: 'turi būti „Prisijungta“ ir „Modulis įjungtas“.' },
      { n: 2, target: `${part(2)} h2`, label: 'Pasirinktos kortelės taisyklės', text: 'taškų kaupimas ir panaudojimas, kaip nustatyta partnerių portale.' },
      { n: 3, target: `${part(2)} button`, label: 'Atnaujinti', text: 'parsiunčia naujausias taisykles.' },
    ],
  },
  {
    id: 'shopify-api',
    app: 'shopify-admin',
    url: at('/app/settings'),
    ready: 'input[name="apiKey"]',
    viewport,
    alt: 'Puslapio „Nustatymai“ dalis „API prisijungimo duomenys“: API raktas, API slaptažodis, aplinka ir mygtukas „Patikrinti ir išsaugoti“.',
    clip: part(1),
    pad: 24,
    marks: [
      { n: 1, target: 'input[name="apiKey"]', closest: 'div', label: 'API raktas', text: 'raktas iš partnerių portalo.' },
      { n: 2, target: 'input[name="apiSecret"]', closest: 'div', label: 'API slaptažodis', text: 'rodomas tik kuriant raktą.' },
      { n: 3, target: 'select[name="environment"]', closest: 'div', label: 'Aplinka', text: '„Produkcija“ – tikra aplinka, „Testavimas“ – bandomoji.' },
      { n: 4, target: `${part(1)} button[type="submit"]`, label: 'Patikrinti ir išsaugoti', text: 'programėlė iškart patikrina raktą.' },
      { n: 5, target: `${part(1)} strong`, closest: 'div', label: 'Partneris', text: 'raktas priimtas; rodomas jūsų prekės ženklas.' },
    ],
  },
  {
    id: 'shopify-parduotuve',
    app: 'shopify-admin',
    url: at('/app/settings'),
    ready: 'select[name="shopId"]',
    viewport,
    alt: 'Puslapio „Nustatymai“ dalis „Parduotuvė ir lojalumo kortelė“: pasirinkta parduotuvė ir kortelė.',
    clip: part(2),
    pad: 24,
    marks: [
      { n: 1, target: 'select[name="shopId"]', closest: 'div', label: 'Parduotuvė', text: 'jos vardu registruojami užsakymai.' },
      { n: 2, target: 'select[name="cardId"]', closest: 'div', label: 'Lojalumo kortelė', text: 'joje klientai kaupia taškus.' },
      { n: 3, target: `${part(2)} button[type="submit"]`, label: 'Išsaugoti ir sinchronizuoti', text: 'išsaugo pasirinkimą ir parsiunčia kortelės taisykles.' },
    ],
  },
  {
    id: 'shopify-elgsena',
    app: 'shopify-admin',
    url: at('/app/settings'),
    ready: 'input[name="awardStatuses"]',
    viewport,
    alt: 'Puslapio „Nustatymai“ dalis „Elgsenos nustatymai“: jungiklis „Įjungti modulį“, užsakymo statusai taškams ir jungikliai atskiroms dalims.',
    clip: part(3),
    pad: 24,
    marks: [
      { n: 1, target: `${part(3)} button[type="button"]`, nth: 1, closest: 'div', label: 'Įjungti modulį', text: 'išjungus klientai nieko nemato, o užsakymai nesiunčiami.' },
      { n: 2, target: 'input[name="awardStatuses"][value="paid"]', closest: 'label', to: 'input[name="awardStatuses"][value="partially_fulfilled"]', label: 'Taškų suteikimo statusai', text: 'kokios būsenos užsakymams skiriami taškai.' },
      { n: 3, target: 'input[name="cancelStatuses"][value="cancelled"]', closest: 'label', to: 'input[name="cancelStatuses"][value="voided"]', label: 'Atšaukimo statusai', text: 'kada skirti taškai atimami.' },
      { n: 4, target: 'input[name="refundStatuses"][value="refunded"]', closest: 'label', to: 'input[name="refundStatuses"][value="partially_refunded"]', label: 'Grąžinimo statusai', text: 'kada taškai atimami pagal grąžintą sumą.' },
      { n: 5, target: `${part(3)} button[type="button"]`, nth: 2, closest: 'div', label: 'Atskiros dalys', text: 'nuo QR prisijungimo iki produktų kėlimo – kiekvieną galite įjungti ir išjungti atskirai.' },
      { n: 6, target: `${part(3)} button[type="submit"]`, label: 'Išsaugoti elgsenos nustatymus', text: 'išsaugo šią dalį.' },
    ],
  },
  {
    id: 'shopify-transakcijos',
    app: 'shopify-admin',
    url: at('/app/transactions'),
    ready: 'table tbody tr',
    viewport,
    alt: 'Programėlės puslapis „Transakcijos“: parduotuvė, kortelė, susietų klientų skaičius ir transakcijų sąrašas.',
    clip: part(1),
    clipTo: 'table tbody tr:nth-child(6)',
    pad: 24,
    marks: [
      { n: 1, target: part(1), label: 'Suvestinė', text: 'parduotuvė, kortelė, paskutinė sinchronizacija ir susieti klientai.' },
      { n: 2, target: `${part(2)} button`, nth: 1, to: `${part(2)} button`, toNth: 2, label: 'Transakcijos ir Klientai', text: 'perjungia sąrašą.' },
      { n: 3, target: 'table thead tr', label: 'Sąrašas', text: 'data, tipas, taškai, užsakymas, klientas ir statusas.' },
    ],
  },
]

export default shots
