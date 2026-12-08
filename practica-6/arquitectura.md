# Arquitectura de Maat Presupuesto (C4)

Maat Presupuesto lleva el presupuesto de cada empresa por cuenta contable, no por centro de costo: cada cuenta tiene sus líneas de detalle, cada una con su responsable (el área que la presupuesta) y un monto por mes. Carga el real que sale de la contabilidad, donde cada gasto trae su centro de costo (CeCo). Las reglas de distribución reparten lo compartido, primero los montos fijos y después el resto en pedazos, por porcentaje o según una base, y la misma regla reparte el presupuesto de la cuenta y lo real. Al cerrar el mes se guarda la foto del cierre, y el tablero muestra la ejecución de cada área: lo real contra lo presupuestado, del mes, del período y acumulado.

## Nivel 1: contexto

```mermaid
flowchart TB
    contador["<b>Contador o analista de presupuesto</b><br/>[Persona]<br/>Carga los catálogos, el presupuesto, el real y las reglas de distribución; aprueba el presupuesto, corre el cierre y administra los usuarios"]
    gerente["<b>Responsable de área o gerente</b><br/>[Persona]<br/>Consulta el presupuesto y el tablero de sus áreas"]
    maat["<b>Maat Presupuesto</b><br/>[Sistema]<br/>Presupuesto por cuenta contable, reparto de lo compartido con reglas y ejecución por área"]
    contable["<b>Sistema contable de la empresa</b><br/>(p. ej. Maat)<br/>[Sistema externo]<br/>Registra el gasto real en su libro diario"]

    contador -- "carga presupuesto, real y reglas; corre el cierre" --> maat
    gerente -- "consulta su tablero" --> maat
    contable -- "entrega el archivo del real" --> contador
    contable -. "«Traer de Maat», segundo paso" .-> maat

    classDef persona fill:#08427b,stroke:#052e56,color:#fff
    classDef sistema fill:#1168bd,stroke:#0b4884,color:#fff
    classDef externo fill:#999999,stroke:#6b6b6b,color:#fff
    class contador,gerente persona
    class maat sistema
    class contable externo
```

**Por qué este diseño:**

- **El real entra por archivo y no por una integración directa con la contabilidad.** Elegí el archivo porque priorizo la **interoperabilidad** sobre tener los datos en tiempo real: cualquier sistema contable sabe exportar un archivo, y así Maat Presupuesto no depende de la API de un proveedor. El costo es que el real llega con el retraso de la exportación, lo que basta para un control mensual. En un segundo paso, el botón «Traer de Maat» lee de la API de Maat el catálogo, los centros y los asientos contabilizados, cambiando solo un adaptador del borde (la flecha punteada; decisión 37 y [ADR-4](../docs/adr/0004-sistema-independiente-con-real-por-archivo.md)). A Maat no se le cambia nada.
- **El presupuesto controla y no bloquea, y la distribución corre al cierre.** Elegí comparar después del gasto porque priorizo la **simplicidad** y la **disponibilidad** sobre el control previo: Maat Presupuesto no se mete en el flujo de compras de la empresa, así que si se cae nadie deja de trabajar. El costo es que el desvío se ve después de que ocurrió.

## Nivel 2: contenedores

```mermaid
flowchart TB
    contador["<b>Contador o analista de presupuesto</b><br/>[Persona]"]
    gerente["<b>Responsable de área o gerente</b><br/>[Persona]"]
    contable["<b>Sistema contable de la empresa</b><br/>(p. ej. Maat)<br/>[Sistema externo]"]
    archivo[/"<b>Archivo del real</b><br/>[Excel o CSV]"/]

    subgraph maat["Maat Presupuesto (sitio y API en Vercel, base en Azure: ADR-1)"]
        app["<b>App web</b><br/>[Flutter web, PWA]<br/>Pantallas de catálogos, presupuesto, reglas, carga del real, cierre, tablero, usuarios y roles; service worker escrito a mano que guarda en caché solo CanvasKit y las fuentes"]
        api["<b>API</b><br/>[Python, FastAPI]<br/>Valida el login y los permisos, y expone los catálogos, el presupuesto y sus ajustes, el real, las reglas, el cierre y el tablero; las reglas de negocio son funciones puras en presupuesto/"]
        db[("<b>Base de datos</b><br/>[PostgreSQL]<br/>Empresas, usuarios y roles; cuentas, centros y áreas; presupuesto y ajustes, real, reglas y bases, y la foto del cierre. Cada empresa, separada con RLS")]
    end

    contable -- "exporta" --> archivo
    contador -- "sube el archivo, carga presupuesto y reglas, corre el cierre" --> app
    gerente -- "consulta su tablero" --> app
    archivo -. "se sube desde la app" .-> app
    app -- "JSON sobre HTTPS" --> api
    api -- "lee y escribe (SQL)" --> db

    classDef persona fill:#08427b,stroke:#052e56,color:#fff
    classDef contenedor fill:#438dd5,stroke:#2e6295,color:#fff
    classDef externo fill:#999999,stroke:#6b6b6b,color:#fff
    class contador,gerente persona
    class app,api,db contenedor
    class contable,archivo externo
```

El CI no es un contenedor en ejecución: corre en GitHub Actions (`.github/workflows/ci.yml`) y, en cada pull request, ejecuta pytest contra un PostgreSQL desechable (`pruebas`), el formato, el análisis y los tests de Flutter (`flutter`) y el análisis de SonarQube Cloud (`sonar`); `main` solo acepta cambios con `pruebas` y `flutter` en verde.

**Por qué este diseño:**

- **Las reglas son funciones puras separadas de la API y de la base.** Elegí separarlas porque después vamos a integrar Maat Presupuesto con Maat y sus módulos que hacen falta: priorizo la **mantenibilidad** y la **portabilidad** sobre la velocidad de desarrollo. Las reglas no dependen de FastAPI ni de PostgreSQL, así que se pueden llevar a Maat sin reescribirlas y se prueban con pytest sin levantar nada. Por la misma razón el stack (Python, FastAPI, PostgreSQL, Flutter web) es el mismo de Maat. El costo es escribir una capa más que traduzca entre la base y las reglas.
- **La app es una PWA instalable, sin modo offline.** Elegí no guardar en el navegador nada de lo que responde la API porque priorizo la **seguridad** sobre la disponibilidad sin conexión: el token de acceso vive solo en memoria (decisión 54) y los datos de una empresa no se quedan en el equipo (decisión 24). El service worker, escrito a mano, guarda solo CanvasKit y las fuentes, que traen la versión en la dirección, para que la app cargue más rápido. El costo es que sin red la app no abre, ni siquiera para ver el tablero.

## Qué le corregí al borrador de la IA

- **Tecnologías:** no quité ninguna. Pregunté si eran las mismas de Maat: sí, el stack es el mismo a propósito, para poder llevar después las reglas y las pantallas a Maat.
- **Contenedores:** no sobraba ni faltaba ninguno. Aclaré que, cuando escribí este documento, en el repo solo existían las reglas en Python, las pruebas y el CI; la app, la API y la base eran lo planeado.
- **Justificación de separar las reglas:** el borrador decía solo «mantenibilidad y testeabilidad». La razón real es que después vamos a integrar el sistema con Maat y sus módulos, y por eso agregué Maat como ejemplo de sistema contable y la flecha de integración futura en el nivel 1.
- **Hosting:** no estaba decidido, así que quedó «por definir» en vez de inventar un proveedor. Después se decidió en el [ADR-1](../docs/adr/0001-sitio-y-api-en-vercel-base-en-azure.md).
