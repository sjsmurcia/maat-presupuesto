# ADR-4: Sistema independiente, con el real por archivo y después de Maat

- **Estado:** propuesta
- **Fecha:** 2026-11-30
- **Decisión vigente:** la 1, la 2 y la 37 de [`docs/decisiones.md`](../decisiones.md). Este ADR cuenta el contexto y las consecuencias.

## Contexto

- A futuro, Maat Presupuesto será el módulo de presupuesto de Maat (el ERP contable de la firma) y leerá lo real del libro diario (decisión 1).
- Hoy es el proyecto final de Ingeniería de Software II: tiene que funcionar solo, con repo público y sin depender de que Maat cambie.
- A Maat no se le cambia nada (decisión 37).
- Lo real, el catálogo y los centros ya viven en la contabilidad; no queremos tener la misma información dos veces (decisión 37).
- Lo real se compara por mes (decisión 7), así que basta con que llegue una vez al mes, al cierre.

Opciones que se compararon:

1. **Construirlo desde el inicio como módulo dentro de Maat.** Obliga a cambiar Maat, y el proyecto del curso dependería de otro sistema.
2. **Sistema independiente que lee de la API de Maat desde el primer día.** Solo serviría con Maat, y sin esa conexión el producto no se puede probar ni mostrar.
3. **Sistema independiente: lo real entra primero por archivo y después de Maat, cambiando solo un adaptador del borde.**

## Decisión

Elegimos la opción 3, en dos pasos dentro de la v1:

- **Primer paso, por archivo (Excel o CSV):** con las columnas de la importación de asientos de Maat más el centro (`comprobante, fecha, descripcion, cuenta, centro_costo, debe, haber` y, opcional, `descripcion_linea`). Los catálogos entran la primera vez por archivo, con plantillas (decisión 39).
- **Segundo paso, «Traer de Maat»:** un adaptador del borde lee de la API de Maat el catálogo, los centros y los asientos contabilizados, con un botón junto a «Importar archivo». El dominio no cambia.
- **Aquí se guarda solo lo propio:** tipo, área y regla de cada centro, bases y presupuesto.
- **El mismo stack de Maat** (Python, FastAPI, PostgreSQL, Flutter web), para llevar el sistema a Maat sin reescribirlo.

## Consecuencias

**Lo que ganamos:**

- Sirve con cualquier sistema contable que sepa exportar un archivo, no solo con Maat (decisión 2).
- Maat no se toca: el proyecto avanza sin esperar cambios de otro sistema.
- Pasar de archivo a Maat es cambiar un adaptador del borde: el dominio, las reglas y las pantallas no cambian. Lo mismo pasará con el login (decisión 50).
- El dominio se prueba con pytest sin Maat y sin base.

**Lo que sacrificamos:**

- **Lo real llega con el retraso de la exportación.** Alcanza para un control mensual, no para ver el gasto en el momento.
- **Hasta el segundo paso, cada mes alguien sube el archivo a mano.** Con «Traer de Maat», cada mes solo se revisa y se cierra (decisión 38).
- **Un archivo puede venir mal.** Por eso entra entero o no entra (decisión 40), y un archivo nuevo del mes abierto reemplaza completo al anterior (decisión 41).
- **Mientras no llegue «Traer de Maat», el catálogo y los centros se mantienen aquí y en la contabilidad.**