// Service worker de Maat Presupuesto, escrito a mano en lugar del que genera
// Flutter. Guarda solo lo que nunca cambia en la misma dirección, para cargar
// más rápido. La página, la app y la API van siempre a la red: sin red, la app
// no abre.

// Cambiar el número para vaciar la caché: al activarse, el worker nuevo borra
// las cachés con otro nombre.
const NOMBRE_CACHE = 'maat-presupuesto-v1';

// Sus direcciones llevan la versión (el motor de Flutter, la de la fuente):
// un archivo nuevo llega con otra dirección, así que lo guardado nunca queda
// viejo. Lo del sitio no tiene hash en el nombre y por eso no se guarda.
const DIRECCIONES_CON_VERSION = [
  'https://www.gstatic.com/flutter-canvaskit/',
  'https://fonts.gstatic.com/',
];

self.addEventListener('install', () => {
  self.skipWaiting();
});

self.addEventListener('activate', (evento) => {
  evento.waitUntil(borrarCachesViejas().then(() => self.clients.claim()));
});

self.addEventListener('fetch', (evento) => {
  if (!esArchivoConVersion(evento.request)) return;
  evento.respondWith(responderDesdeLaCache(evento));
});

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
