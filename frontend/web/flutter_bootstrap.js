{{flutter_js}}
{{flutter_build_config}}

// Se registra sw.js, el nuestro. Sin serviceWorkerSettings en load(), Flutter
// no registra el que genera él.
if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('sw.js');
  });
}

// La pantalla de «Cargando» de index.html se quita cuando la app ya corre.
_flutter.loader.load({
  onEntrypointLoaded: async (motor) => {
    const app = await motor.initializeEngine();
    await app.runApp();
    document.getElementById('cargando')?.remove();
  },
});
