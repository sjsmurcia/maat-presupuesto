// Service worker de Maat Presupuesto, escrito a mano en lugar del que genera
// Flutter, para decidir aquí qué se guarda en el navegador y qué no.

// Cambiar el número cuando cambie la lista de abajo o la estrategia: al
// activarse, el worker nuevo borra las cachés con otro nombre.
const NOMBRE_CACHE = 'maat-presupuesto-v1';

// Lo mínimo para que la app abra sin red, y que existe en cualquier build:
// addAll es todo o nada. Lo demás (CanvasKit, fuentes, assets) se guarda la
// primera vez que pasa por aquí.
const ARCHIVOS_AL_INSTALAR = [
  '.',
  'flutter_bootstrap.js',
  'main.dart.js',
  'manifest.json',
  'favicon.png',
  'icons/Icon-192.png',
  'icons/Icon-512.png',
];

self.addEventListener('install', (evento) => {
  evento.waitUntil(guardarArchivosAlInstalar());
});

self.addEventListener('activate', (evento) => {
  evento.waitUntil(borrarCachesViejas());
});

self.addEventListener('fetch', (evento) => {
  if (!esArchivoDelSitio(evento.request)) return;
  evento.respondWith(redPrimero(evento));
});

async function guardarArchivosAlInstalar() {
  const cache = await caches.open(NOMBRE_CACHE);
  await cache.addAll(ARCHIVOS_AL_INSTALAR);
  await self.skipWaiting();
}

// También borra las cachés del service worker de Flutter, si quedó de un
// despliegue anterior.
async function borrarCachesViejas() {
  const nombres = await caches.keys();
  const viejas = nombres.filter((nombre) => nombre !== NOMBRE_CACHE);
  await Promise.all(viejas.map((nombre) => caches.delete(nombre)));
  await self.clients.claim();
}

// La API nunca pasa por la caché: sus respuestas son datos de una empresa y
// una sesión (D24 y D54), y no deben quedar en el navegador después de salir.
function esArchivoDelSitio(pedido) {
  const url = new URL(pedido.url);
  return (
    pedido.method === 'GET' &&
    url.origin === self.location.origin &&
    !url.pathname.startsWith('/api/')
  );
}

// Red primero porque Flutter no le pone hash a sus archivos (main.dart.js se
// llama igual en cada build): con caché primero se quedaría la versión vieja.
async function redPrimero(evento) {
  try {
    const respuesta = await fetch(evento.request);
    if (respuesta.ok) {
      evento.waitUntil(guardarCopia(evento.request, respuesta.clone()));
    }
    return respuesta;
  } catch {
    return responderSinRed(evento.request);
  }
}

async function guardarCopia(pedido, respuesta) {
  const cache = await caches.open(NOMBRE_CACHE);
  await cache.put(pedido, respuesta);
}

// Sin red, una navegación abre la página de inicio: la app usa rutas con # y
// todas sus pantallas salen de la misma página.
async function responderSinRed(pedido) {
  const cache = await caches.open(NOMBRE_CACHE);
  const guardada = await cache.match(pedido);
  if (guardada) return guardada;
  if (pedido.mode === 'navigate') {
    const inicio = await cache.match('.');
    if (inicio) return inicio;
  }
  return Response.error();
}
