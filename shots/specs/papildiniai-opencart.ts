import type { Shot } from '../types.ts'

// The demo OpenCart shop (shots/shops/opencart): the extension connected with the demo key, the
// member Simona with a complete order. {token} is the administration's own token (run.ts). The
// shop has no Lithuanian pack: its own words are English, the extension's are Lithuanian.
const admin = (route: string) => `/admin/index.php?route=${route}&user_token={token}`
const tab = (name: string) => `${admin('extension/loyalty_lt/module/loyalty_lt')}&llt_tab=${name}`
const row = '.row'
const card = (inside: string) => `.loyalty-lt-admin .card:has(${inside})`
const shopCard = card('select[name="shop_id"]')
const showCard = card('input[name="toggle[enable_plugin]"]')
const statusCard = card('select[name="award_statuses[]"]')
const moduleRow = 'tr:has(a[href*="loyalty_lt"])'

const shots: Shot[] = [
  {
    id: 'opencart-ikelti',
    app: 'opencart-admin',
    url: admin('marketplace/installer'),
    ready: '#button-upload',
    viewport: [1440, 560],
    alt: 'OpenCart puslapis „Extension Installer“: meniu „Extensions“, įkėlimo mygtukas viršuje dešinėje ir įkeltas plėtinys „Loyalty.lt“ sąraše.',
    marks: [
      { n: 1, target: '#menu-extension > a', label: 'Extensions', text: 'meniu. Jame – „Installer“ ir „Extensions“.' },
      { n: 2, target: '#button-upload', label: 'Įkėlimo mygtukas', text: 'pasirinkite atsisiųstą failą.' },
      { n: 3, target: 'table tbody tr:has(.btn-info)', nth: 1, label: 'Loyalty.lt', text: 'įkeltas plėtinys. Žalias mygtukas jį įdiegia, įdiegus jis tampa oranžiniu.' },
    ],
  },
  {
    id: 'opencart-moduliai',
    app: 'opencart-admin',
    url: `${admin('marketplace/extension')}&type=module`,
    ready: moduleRow,
    alt: 'OpenCart modulių sąrašo eilutė „Loyalty.lt“ su redagavimo ir išdiegimo mygtukais.',
    setup: [{ scroll: moduleRow }],
    clip: moduleRow,
    pad: 44,
    marks: [
      { n: 1, target: `${moduleRow} td:first-child`, label: 'Loyalty.lt', text: 'plėtinys modulių sąraše.' },
      { n: 2, target: `${moduleRow} .btn-primary`, label: 'Redagavimo mygtukas', text: 'atidaro plėtinio nustatymus.' },
      { n: 3, target: `${moduleRow} .btn-danger`, label: 'Išdiegimo mygtukas', text: 'kol plėtinys neįdiegtas, čia yra žalias diegimo mygtukas.' },
    ],
  },
  {
    id: 'opencart-apzvalga',
    app: 'opencart-admin',
    url: tab('overview'),
    ready: '.loyalty-lt-admin .card',
    alt: 'Plėtinio skirtukas „Apžvalga“: paruošimo žingsniai ir lentelė su ryšiu, parduotuve, kortele ir taisyklėmis.',
    clip: '.nav-tabs',
    clipTo: '.loyalty-lt-admin .card:has(table)',
    pad: 44,
    marks: [
      { n: 1, target: '.nav-tabs', label: 'Skirtukai', text: 'apžvalga, API nustatymai, bendri nustatymai ir produktų eksportas.' },
      { n: 2, target: '.loyalty-lt-admin .card', nth: 1, label: 'Paruošimas', text: 'ką jau padarėte ir kas dar liko.' },
      { n: 3, target: '.loyalty-lt-admin .card:has(table) tr', nth: 1, label: 'Ryšys', text: 'turi būti parašyta „Prijungta“.' },
      { n: 4, target: '.loyalty-lt-admin .card:has(table) tr', nth: 2, toNth: 8, to: '.loyalty-lt-admin .card:has(table) tr', label: 'Su kuo dirba plėtinys', text: 'partneris, parduotuvė, kortelė ir jos taisyklės.' },
    ],
  },
  {
    id: 'opencart-api',
    app: 'opencart-admin',
    url: tab('api'),
    ready: 'input[name="key"]',
    alt: 'Skirtukas „API nustatymai“: integracijos jungiklis, laukai „API raktas“ ir „API slaptažodis“, aplinka ir mygtukas „Išsaugoti ir patikrinti“.',
    clip: '.nav-tabs',
    clipTo: '.loyalty-lt-admin button.btn-primary',
    pad: 20,
    marks: [
      { n: 1, target: '.nav-tabs .nav-link.active', label: 'API nustatymai', text: 'prisijungimo prie Loyalty.lt duomenys.' },
      { n: 2, target: 'input[name="enabled"]', closest: row, label: 'Integracija', text: 'išjungus parduotuvė su Loyalty.lt nebendrauja.' },
      { n: 3, target: 'input[name="key"]', closest: row, label: 'API raktas', text: 'raktas iš partnerių portalo.' },
      { n: 4, target: 'input[name="secret"]', closest: row, label: 'API slaptažodis', text: 'rodomas tik kuriant raktą. Išsaugotas čia nebematomas.' },
      { n: 5, target: 'select[name="environment"]', closest: row, label: 'Aplinka', text: 'gyva arba bandomoji – ta, kuriai sukurtas raktas.' },
      { n: 6, target: '.loyalty-lt-admin button.btn-primary', label: 'Išsaugoti ir patikrinti', text: 'plėtinys iškart patikrina raktą.' },
    ],
  },
  {
    id: 'opencart-parduotuve',
    app: 'opencart-admin',
    url: tab('general'),
    ready: 'select[name="shop_id"]',
    alt: 'Skirtuko „Bendri nustatymai“ dalis „Parduotuvė ir kortelė“: pasirinkta parduotuvė ir lojalumo kortelė.',
    clip: shopCard,
    pad: 20,
    marks: [
      { n: 1, target: 'select[name="shop_id"]', closest: row, label: 'Parduotuvė', text: 'jos vardu registruojami užsakymai.' },
      { n: 2, target: 'select[name="card_id"]', closest: row, label: 'Lojalumo kortelė', text: 'joje klientai kaupia taškus.' },
      { n: 3, target: `${shopCard} button.btn-primary`, label: 'Išsaugoti ir atnaujinti taisykles', text: 'išsaugo pasirinkimą ir parsiunčia naujausias taisykles.' },
    ],
  },
  {
    id: 'opencart-rodymas',
    app: 'opencart-admin',
    url: tab('general'),
    ready: 'select[name="shop_id"]',
    alt: 'Skirtuko „Bendri nustatymai“ dalis „Kas rodoma parduotuvėje“: jungikliai kiekvienai Loyalty.lt daliai.',
    clip: showCard,
    pad: 20,
    marks: [
      { n: 1, target: 'input[name="toggle[enable_plugin]"]', closest: row, label: 'Loyalty.lt parduotuvėje', text: 'pagrindinis jungiklis. Išjungus klientai nieko nemato.' },
      { n: 2, target: 'input[name="toggle[qr_login]"]', closest: row, label: 'Atskiros dalys', text: 'nuo QR prisijungimo iki SMS sutikimo – kiekvieną galite įjungti ir išjungti atskirai.' },
    ],
  },
  {
    id: 'opencart-busenos',
    app: 'opencart-admin',
    url: tab('general'),
    ready: 'select[name="award_statuses[]"]',
    alt: 'Skirtuko „Bendri nustatymai“ dalis „Užsakymų būsenos“: kada taškai skiriami, atšaukiami ir grąžinami.',
    clip: statusCard,
    clipTo: `${statusCard} ~ .btn-primary`,
    pad: 20,
    marks: [
      { n: 1, target: 'select[name="award_statuses[]"]', closest: row, label: 'Taškai skiriami', text: 'nieko nepasirinkus – kai užsakymas įvykdytas.' },
      { n: 2, target: 'select[name="cancel_statuses[]"]', closest: row, label: 'Taškai atšaukiami', text: 'skirti taškai atimami, panaudoti grąžinami.' },
      { n: 3, target: 'select[name="refund_statuses[]"]', closest: row, label: 'Taškai grąžinami', text: 'taškai atimami pagal grąžintą sumą.' },
      { n: 4, target: `${statusCard} ~ .btn-primary`, label: 'Išsaugoti', text: 'išsaugo jungiklius ir būsenas.' },
    ],
  },
  {
    id: 'opencart-uzsakymas',
    app: 'opencart-admin',
    url: `${admin('sale/order.info')}&order_id=3`,
    ready: '#loyalty-lt-order',
    alt: 'Skydelis „Loyalty.lt“ OpenCart užsakymo puslapio apačioje: įrašas užregistruotas, klientas susietas, skirti taškai ir antspaudas.',
    setup: [{ scroll: '#loyalty-lt-order' }],
    clip: '#loyalty-lt-order',
    pad: 44,
    marks: [
      { n: 1, target: '#loyalty-lt-order tr:nth-child(1) th', label: 'Įrašas Loyalty.lt', text: 'ar pirkimas užregistruotas.' },
      { n: 2, target: '#loyalty-lt-order tr:nth-child(2) th', to: '#loyalty-lt-order tr:nth-child(3) th', label: 'Klientas ir kortelė', text: 'ar klientas susietas su Loyalty.lt.' },
      { n: 3, target: '#loyalty-lt-order tr:nth-child(4) th', to: '#loyalty-lt-order tr:nth-child(5) th', label: 'Skirta ir antspaudas', text: 'kiek taškų skirta ir ar pridėtas antspaudas.' },
      { n: 4, target: '#loyalty-lt-order tr:nth-child(6) th', to: '#loyalty-lt-order tr:nth-child(7) th', label: 'Išsiųsta', text: 'kada pirkimas išsiųstas ir kokiu numeriu.' },
    ],
  },
  {
    id: 'opencart-eksportas',
    app: 'opencart-admin',
    url: tab('export'),
    ready: 'input[name="export_enabled"]',
    alt: 'Skirtukas „Produktų eksportas“: automatinis eksportas, kategorijų susiejimas ir mygtukas „Eksportuoti dabar“.',
    clip: '.nav-tabs',
    clipTo: '.loyalty-lt-admin .card:last-of-type',
    pad: 20,
    marks: [
      { n: 1, target: 'input[name="export_enabled"]', closest: row, label: 'Automatinis eksportas', text: 'prekės atnaujinamos pačios pasirinktu dažnumu.' },
      { n: 2, target: 'select[name="export_frequency"]', closest: row, label: 'Dažnumas', text: 'kaip dažnai vyksta automatinis eksportas.' },
      { n: 3, target: '.loyalty-lt-admin table', label: 'Kategorijos', text: 'kiekvienai parduotuvės kategorijai parinkite Loyalty.lt kategoriją.' },
      { n: 4, target: 'button[name="export_now"], .loyalty-lt-admin .card:last-of-type button.btn-primary', label: 'Eksportuoti dabar', text: 'paleidžia eksportą iškart.' },
    ],
  },
  {
    id: 'opencart-krepselis',
    app: 'opencart',
    url: '/index.php?route=product/product&product_id=40',
    ready: '#button-cart',
    alt: 'Loyalty.lt langelis OpenCart krepšelyje: kliento taškų likutis, laukas taškams panaudoti ir laukas kupono kodui.',
    setup: [{ click: '#button-cart' }, { pause: 2000 }, { goto: '/index.php?route=checkout/cart' }, { wait: '.loyalty-lt-box__balance' }],
    clip: '.loyalty-lt-box',
    pad: 14,
    marks: [
      { n: 1, target: '.loyalty-lt-box__balance', label: 'Likutis', text: 'kiek taškų klientas turi.' },
      { n: 2, target: '.loyalty-lt-box .loyalty-lt-row', nth: 1, label: 'Panaudoti taškus', text: 'klientas įrašo, kiek taškų panaudoti šiam krepšeliui.' },
      { n: 3, target: '.loyalty-lt-coupons', label: 'Loyalty.lt kupono kodas', text: 'kuponas iš programėlės.' },
    ],
  },
  {
    id: 'opencart-qr',
    app: 'opencart-guest',
    url: '/index.php?route=account/login',
    ready: '.loyalty-lt-qr__code canvas, .loyalty-lt-qr__code img, .loyalty-lt-qr__code svg',
    alt: 'Loyalty.lt langelis OpenCart prisijungimo puslapyje: QR kodas, kodas įvedimui ranka ir nuorodos į programėlę.',
    clip: '.loyalty-lt-qr',
    pad: 14,
    marks: [
      { n: 1, target: '.loyalty-lt-qr__code', label: 'QR kodas', text: 'klientas nuskaito jį Loyalty.lt programėlėje ir patvirtina.' },
      { n: 2, target: '.loyalty-lt-qr__manual', label: 'Kodas įvedimui ranka', text: 'jei nuskaityti nepavyksta.' },
      { n: 3, target: '.loyalty-lt-qr__get', label: 'App Store ir Google Play', text: 'tiems, kas programėlės dar neturi.' },
    ],
  },
]

export default shots
