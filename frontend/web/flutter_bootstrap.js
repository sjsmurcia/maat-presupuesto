{{flutter_js}}
{{flutter_build_config}}

// Se registra sw.js, el nuestro. Sin serviceWorkerSettings en load(), Flutter
// no registra el que genera él.
if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('sw.js');
  });
}

_flutter.loader.load({
  config: {
    // CanvasKit sale del mismo sitio y no del CDN de Google, para que el
    // service worker lo guarde y la app abra sin red.
    canvasKitBaseUrl: 'canvaskit/',
  },
});
