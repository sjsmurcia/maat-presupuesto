{{flutter_js}}
{{flutter_build_config}}

// Se registra sw.js, el nuestro. Sin serviceWorkerSettings en load(), Flutter
// no registra el que genera él.
if ('serviceWorker' in navigator) {
  window.addEventListener('load', () => {
    navigator.serviceWorker.register('sw.js');
  });
}

_flutter.loader.load();
