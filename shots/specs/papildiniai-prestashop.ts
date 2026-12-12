import type { Shot } from '../types.ts'

// The demo PrestaShop shop (shots/shops/presta): the module connected with the demo key, the member
// Simona with a delivered order. {token} is the back office's own token (run.ts). The module's
// screens are the same as the WooCommerce plugin's, so are the selectors.
const tab = (name: string) => `/admin-dev/improve/modules/manage/action/configure/loyaltylt?llt_tab=${name}&_token={token}`
const field = '.loyalty-lt-field'
const shopPanel = '.loyalty-lt-panel:has(#loyalty_shop_id)'
const showPanel = '.loyalty-lt-panel:has(input[name="loyalty_enable_plugin"])'
const toggle = (name: string) => `.loyalty-lt-switch:has(input[name="${name}"])`
const statuses = (event: string) => `.loyalty-lt-checks:has(input[name="loyalty_${event}_statuses[]"])`

const shots: Shot[] = [
  {
    id: 'presta-ikelti',
    app: 'presta-admin',
    url: '/admin-dev/improve/modules/manage?_token={token}',
    ready: '#page-header-desc-configuration-add_module',
    viewport: [1440, 780],
    alt: 'PrestaShop puslapis „Modulio valdymas“: meniu „Moduliai → Modulių valdymas“ ir mygtukas „Įkelti modulį“ viršuje dešinėje.',
    marks: [
      { n: 1, target: '#subtab-AdminModulesSf', label: 'Modulių valdymas', text: 'meniu „Moduliai“.' },
      { n: 2, target: '#page-header-desc-configuration-add_module', label: 'Įkelti modulį', text: 'atidaro langą, kuriame pasirenkate atsisiųstą zip failą.' },
    ],
  },
  {
    id: 'presta-apzvalga',
    app: 'presta-admin',
    url: tab('overview'),
    ready: '.loyalty-lt-steps',
    alt: 'Modulio skirtukas „Apžvalga“: būsena „Prijungta“, paruošimo žingsniai, ryšio duomenys, taškų kaupimo taisyklė ir „Cron“ adresas.',
    clip: '.loyalty-lt-admin',
    pad: 20,
    marks: [
      { n: 1, target: '.loyalty-lt-tabs', label: 'Skirtukai', text: 'apžvalga, API nustatymai, bendri nustatymai ir produktų eksportas.' },
      { n: 2, target: '.loyalty-lt-admin__header .loyalty-lt-pill', label: 'Prijungta', text: 'parduotuvė susieta su Loyalty.lt.' },
      { n: 3, target: '.loyalty-lt-panel', nth: 1, label: 'Paruošimas', text: 'ką jau padarėte ir kas dar liko.' },
      { n: 4, target: '.loyalty-lt-panel', nth: 2, label: 'Ryšys', text: 'partneris, parduotuvė ir kortelė, su kuriais dirba modulis.' },
      { n: 5, target: '.loyalty-lt-panel', nth: 3, label: 'Kaip kaupiami taškai', text: 'taisyklė iš partnerių portalo ir aktyvi antspaudų kortelė.' },
      { n: 6, target: '#loyalty-lt-cron', closest: field, label: '„Cron“ adresas', text: 'kad eksportas ir laukiantys užsakymai būtų tvarkomi patys.' },
    ],
  },
  {
    id: 'presta-api',
    app: 'presta-admin',
    url: tab('api'),
    ready: '#loyalty_api_key',
    alt: 'Skirtukas „API nustatymai“: jungiklis „Integracija įjungta“, laukai „API raktas“ ir „API slaptažodis“, aplinka ir mygtukas „Išsaugoti ir patikrinti“.',
    clip: '.loyalty-lt-tabs',
    clipTo: '.loyalty-lt-panel',
    pad: 20,
    marks: [
      { n: 1, target: '.loyalty-lt-tabs a.is-active', label: 'API nustatymai', text: 'prisijungimo prie Loyalty.lt duomenys.' },
      { n: 2, target: toggle('loyalty_api_enabled'), label: 'Integracija įjungta', text: 'išjungus parduotuvė su Loyalty.lt nebendrauja.' },
      { n: 3, target: '#loyalty_api_key', closest: field, label: 'API raktas', text: 'raktas iš partnerių portalo.' },
      { n: 4, target: '#loyalty_api_secret', closest: field, label: 'API slaptažodis', text: 'rodomas tik kuriant raktą. Išsaugotas čia nebematomas.' },
      { n: 5, target: '#loyalty_environment', closest: field, label: 'Aplinka', text: 'gyva arba bandomoji – ta, kuriai sukurtas raktas.' },
      { n: 6, target: '.loyalty-lt-panel button[type="submit"]', label: 'Išsaugoti ir patikrinti', text: 'modulis iškart patikrina raktą.' },
    ],
  },
  {
    id: 'presta-parduotuve',
    app: 'presta-admin',
    url: tab('general'),
    ready: '#loyalty_shop_id',
    alt: 'Skirtuko „Bendri nustatymai“ dalis „Parduotuvė ir kortelė“: pasirinkta parduotuvė, lojalumo kortelė ir jos taisyklės.',
    clip: shopPanel,
    pad: 20,
    marks: [
      { n: 1, target: '#loyalty_shop_id', closest: field, label: 'Parduotuvė', text: 'jos vardu registruojami užsakymai.' },
      { n: 2, target: '#loyalty_card_id', closest: field, label: 'Lojalumo kortelė', text: 'joje klientai kaupia taškus.' },
      { n: 3, target: `${shopPanel} .loyalty-lt-facts`, label: 'Kaupimas ir panaudojimas', text: 'taisyklės iš partnerių portalo. Čia jos tik rodomos.' },
      { n: 4, target: `${shopPanel} button[type="submit"]`, label: 'Išsaugoti ir atnaujinti taisykles', text: 'išsaugo pasirinkimą ir parsiunčia naujausias taisykles.' },
    ],
  },
  {
    id: 'presta-rodymas',
    app: 'presta-admin',
    url: tab('general'),
    ready: '#loyalty_shop_id',
    alt: 'Skirtuko „Bendri nustatymai“ dalis „Kas rodoma parduotuvėje“: jungikliai kiekvienai Loyalty.lt daliai.',
    clip: `${showPanel} h2:first-of-type`,
    clipTo: toggle('loyalty_sms_consent'),
    pad: 44,
    marks: [
      { n: 1, target: toggle('loyalty_enable_plugin'), label: 'Loyalty.lt parduotuvėje', text: 'pagrindinis jungiklis. Išjungus klientai nieko nemato.' },
      { n: 2, target: toggle('loyalty_qr_login'), to: toggle('loyalty_enable_widget'), label: 'Atskiros dalys', text: 'kiekvieną galite įjungti ir išjungti atskirai.' },
      { n: 3, target: toggle('loyalty_sms_consent'), label: 'SMS rinkodaros sutikimo varnelė atsiskaitant', text: 'klientas gali sutikti gauti jūsų SMS žinutes.' },
    ],
  },
  {
    id: 'presta-busenos',
    app: 'presta-admin',
    url: tab('general'),
    ready: '#loyalty_shop_id',
    alt: 'Skirtuko „Bendri nustatymai“ dalis „Užsakymų būsenos“: kada taškai skiriami, atšaukiami ir grąžinami.',
    clip: `${showPanel} h2:last-of-type`,
    clipTo: `${showPanel} button[type="submit"]`,
    pad: 20,
    marks: [
      { n: 1, target: statuses('award'), label: 'Taškai skiriami', text: 'paprastai – kai užsakymas pristatytas.' },
      { n: 2, target: statuses('cancel'), label: 'Taškai atšaukiami', text: 'skirti taškai atimami, panaudoti grąžinami.' },
      { n: 3, target: statuses('refund'), label: 'Taškai grąžinami', text: 'taškai atimami pagal grąžintą sumą.' },
      { n: 4, target: `${showPanel} button[type="submit"]`, label: 'Išsaugoti', text: 'išsaugo jungiklius ir būsenas.' },
    ],
  },
  {
    id: 'presta-uzsakymas',
    app: 'presta-admin',
    url: '/admin-dev/sell/orders/13/view?_token={token}',
    ready: '.loyalty-lt-order-card .loyalty-lt-pill',
    alt: 'Skydelis „Loyalty.lt“ PrestaShop užsakymo puslapyje: būsena „Užregistruota“, klientas, skirti taškai ir antspaudas.',
    clip: '.loyalty-lt-order-card',
    pad: 34,
    marks: [
      { n: 1, target: '.loyalty-lt-order-card .loyalty-lt-pill', label: 'Būsena', text: 'ar pirkimas užregistruotas Loyalty.lt.' },
      { n: 2, target: '.loyalty-lt-order-card .loyalty-lt-facts', nth: 1, label: 'Klientas', text: 'ar paskyra susieta su Loyalty.lt ir kortelės numeris.' },
      { n: 3, target: '.loyalty-lt-order-card .loyalty-lt-facts', nth: 2, label: 'Taškai', text: 'kiek taškų skirta ir ar pridėtas antspaudas.' },
      { n: 4, target: '.loyalty-lt-order-card .loyalty-lt-facts', nth: 3, label: 'Įrašas Loyalty.lt', text: 'kada pirkimas išsiųstas.' },
    ],
  },
  {
    id: 'presta-eksportas',
    app: 'presta-admin',
    url: tab('export'),
    ready: '.loyalty-lt-table',
    alt: 'Skirtukas „Produktų eksportas“: kiek prekių jau yra Loyalty.lt, automatinis eksportas, kategorijų susiejimo lentelė ir mygtukas „Eksportuoti dabar“.',
    clip: '.loyalty-lt-stats',
    clipTo: '.loyalty-lt-panel',
    pad: 20,
    marks: [
      { n: 1, target: '.loyalty-lt-stats', label: 'Prekės Loyalty.lt', text: 'kiek prekių jau rodoma programėlėje.' },
      { n: 2, target: toggle('export_enabled'), label: 'Eksportuoti automatiškai', text: 'prekės atnaujinamos pačios pasirinktu dažnumu.' },
      { n: 3, target: '.loyalty-lt-table', label: 'Kategorijos', text: 'kiekvienai parduotuvės kategorijai parinkite Loyalty.lt kategoriją.' },
      { n: 4, target: '.loyalty-lt-actions button:not([name])', label: 'Išsaugoti', text: 'išsaugo susiejimą.' },
      { n: 5, target: 'button[name="loyalty_lt_trigger_export"]', label: 'Eksportuoti dabar', text: 'paleidžia eksportą iškart.' },
    ],
  },
  {
    id: 'presta-krepselis',
    app: 'presta',
    url: '/index.php?id_product=1&controller=product',
    ready: 'button[data-button-action="add-to-cart"]',
    alt: 'Loyalty.lt langelis PrestaShop krepšelyje: kliento taškų likutis, laukas taškams panaudoti ir laukas kupono kodui.',
    setup: [{ click: 'button[data-button-action="add-to-cart"]' }, { pause: 2500 }, { goto: '/index.php?controller=cart&action=show' }, { wait: '.loyalty-lt-box__balance' }],
    clip: '.loyalty-lt-box',
    pad: 14,
    marks: [
      { n: 1, target: '.loyalty-lt-box__balance', label: 'Likutis', text: 'kiek taškų klientas turi.' },
      { n: 2, target: '.loyalty-lt-box .loyalty-lt-row', nth: 1, label: 'Panaudoti taškus', text: 'klientas įrašo, kiek taškų panaudoti šiam krepšeliui.' },
      { n: 3, target: '.loyalty-lt-coupons', label: 'Loyalty.lt kupono kodas', text: 'kuponas iš programėlės.' },
    ],
  },
  {
    id: 'presta-qr',
    app: 'presta-guest',
    url: '/index.php?controller=authentication',
    ready: '.loyalty-lt-qr__code canvas, .loyalty-lt-qr__code img, .loyalty-lt-qr__code svg',
    alt: 'Loyalty.lt langelis PrestaShop prisijungimo puslapyje: QR kodas, kodas įvedimui ranka ir nuorodos į programėlę.',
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
