// Service worker de Maat Presupuesto, escrito a mano en lugar del que genera
// Flutter. Guarda la app para que abra sin red (D134): con red siempre trae lo
// último, y sin red abre la última copia que guardó. Lo que responde la API
// nunca se guarda: los datos de la empresa no se quedan en el navegador, como
// el token (D54).

// Cambiar el número para vaciar la caché: al activarse, el worker nuevo borra
// las cachés con otro nombre.
const NOMBRE_CACHE = 'maat-presupuesto-v1';

// Sus direcciones llevan la versión (el motor de Flutter, la de la fuente):
// un archivo nuevo llega con otra dirección, así que lo guardado nunca queda
// viejo y se sirve sin ir a la red.
const DIRECCIONES_CON_VERSION = [
  'https://www.gstatic.com/flutter-canvaskit/',
  'https://fonts.gstatic.com/',
];

// Lo que la app pide al arrancar, guardado desde la instalación: sin esto,
// la primera visita no alcanzaría a guardarlo. Las fuentes salen del
// FontManifest.json del build, para no repetirlas aquí.
const ARCHIVOS_PARA_ARRANCAR = [
  './',
  'flutter_bootstrap.js',
  'main.dart.js',
  'manifest.json',
  'estilos.css',
  'favicon.png',
  'assets/AssetManifest.bin.json',
  'assets/FontManifest.json',
];

const PAGINA_DE_INICIO = './';

self.addEventListener('install', (evento) => {
  evento.waitUntil(guardarLaApp().then(() => self.skipWaiting()));
});

self.addEventListener('activate', (evento) => {
  evento.waitUntil(borrarCachesViejas().then(() => self.clients.claim()));
});

self.addEventListener('fetch', (evento) => {
  if (esArchivoConVersion(evento.request)) {
    evento.respondWith(responderDesdeLaCache(evento));
  } else if (esArchivoDeLaApp(evento.request)) {
    evento.respondWith(responderDesdeLaRed(evento));
  }
});

// Cada archivo se guarda por su cuenta: si uno falla, el worker se instala
// igual y ese archivo se guarda la próxima vez que pase por la red.
async function guardarLaApp() {
  const cache = await caches.open(NOMBRE_CACHE);
  const archivos = [...ARCHIVOS_PARA_ARRANCAR, ...(await fuentesDeLaApp())];
  await Promise.allSettled(archivos.map((archivo) => cache.add(archivo)));
}

async function fuentesDeLaApp() {
  try {
    const respuesta = await fetch('assets/FontManifest.json');
    const familias = await respuesta.json();
    return familias.flatMap((familia) =>
      familia.fonts.map((fuente) => `assets/${fuente.asset}`),
    );
  } catch {
    return [];
  }
}

async function borrarCachesViejas() {
  const nombres = await caches.keys();
  const cachesViejas = nombres.filter((nombre) => nombre !== NOMBRE_CACHE);
  await Promise.all(cachesViejas.map((nombre) => caches.delete(nombre)));
}

function esArchivoConVersion(pedido) {
  return (
    pedido.method === 'GET' &&
    DIRECCIONES_CON_VERSION.some((direccion) => pedido.url.startsWith(direccion))
  );
}

function esArchivoDeLaApp(pedido) {
  const direccion = new URL(pedido.url);
  return (
    pedido.method === 'GET' &&
    direccion.origin === self.location.origin &&
    !direccion.pathname.startsWith('/api/')
  );
}

async function responderDesdeLaCache(evento) {
  const cache = await caches.open(NOMBRE_CACHE);
  const guardada = await cache.match(evento.request);
  if (guardada) return guardada;
  const respuesta = await fetch(evento.request);
  if (respuesta.ok) {
    evento.waitUntil(cache.put(evento.request, respuesta.clone()));
  }
  return respuesta;
}

// Una respuesta parcial (206) o de otro sitio no sirve como copia de la app.
async function responderDesdeLaRed(evento) {
  const cache = await caches.open(NOMBRE_CACHE);
  try {
    const respuesta = await fetch(evento.request);
    if (respuesta.status === 200 && respuesta.type === 'basic') {
      evento.waitUntil(cache.put(evento.request, respuesta.clone()));
    }
    return respuesta;
  } catch (sinRed) {
    const guardada = await copiaGuardada(cache, evento.request);
    if (guardada) return guardada;
    throw sinRed;
  }
}

// Una ruta de la app que nunca se guardó abre la página de inicio, que es la
// misma app.
async function copiaGuardada(cache, pedido) {
  const guardada = await cache.match(pedido);
  if (guardada || pedido.mode !== 'navigate') return guardada;
  return cache.match(PAGINA_DE_INICIO);
}
