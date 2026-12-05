# Decisiones vigentes

Lo decidido y su porqué, en una línea cada una. La discusión completa está en Jira (proyecto MP). Si una decisión cambia, se reescribe aquí y el motivo va al commit.

## Vocabulario
- **Partida**: el asiento contable. No se usa para nada más.
- **Línea de detalle**: cada fila del presupuesto dentro de una cuenta.
- **Ejercicio**: el año calendario del presupuesto de una empresa (decisión 55).
- **Período**: un rango de meses seguidos del ejercicio con que la empresa agrupa su ejecución (decisiones 33 y 57).
- **Responsable**: el área que presupuesta una línea de detalle y responde por ella.
- **CeCo / CeBe**: centro de costo (gasto) y centro de beneficio (ingreso). Son una dimensión del asiento, no cuentas.
- **Fotografía**: los porcentajes de una regla, fijos durante su vigencia.
- **Original / vigente**: el presupuesto aprobado, que ya no se edita, y el original más sus ajustes.
- **Ajuste presupuestario**: un traslado, o un aumento o una rebaja, que se registra después de aprobar.
- **Base**: la lista de valores por destino con que una regla reparte por inductor (empleados, metros cuadrados…).

## Producto
1. **Sistema independiente**, con repo público. A futuro será el módulo de presupuesto de Maat (el ERP contable de la firma) y leerá lo real del libro diario; por eso usa el mismo stack.
2. **Lo real entra por archivo** (Excel/CSV), para servir con cualquier sistema contable; en un segundo paso se lee de Maat (decisión 37).
3. **La v1 trabaja solo en lempiras.** El archivo del real llega ya convertido, como queda en el libro.

## Dinero
4. **Dinero en `Decimal` con 2 decimales.** Los pesos, porcentajes y cantidades llevan los que necesiten.
5. **Repartir no pierde ni inventa un centavo**: se trunca y los centavos sobrantes van por mayor residuo.

## Presupuesto
6. **Se presupuestan cuentas contables, no centros de costo.** La fila es cuenta × línea de detalle × responsable × mes. No lleva CeCo, salvo la línea de un gasto compartido, que dice de qué genérico es (decisión 29).
7. **Los meses se agrupan en períodos que define cada empresa** (decisión 33); el tablero muestra mes, período y acumulado.
56. **El presupuesto se guarda por mes, como en SAP, y se captura por año.** Se escribe el total del año de cada línea y el sistema lo reparte parejo en los 12 meses con `repartir_por_pesos`, sin perder centavos; quien quiera mueve meses, por ejemplo el décimo cuarto a junio y el aguinaldo a diciembre. Se guarda un monto por mes porque lo real llega por mes y el tablero compara mes, período y acumulado (decisión 7): con solo el total anual, un gasto de temporada saldría como sobregiro o subejecución sin serlo. Detalla la decisión 6.
58. **Un área inactiva ya no recibe líneas nuevas**, igual que una cuenta inactiva: sus líneas de antes se quedan, pero no se le agregan otras. Se inactiva en vez de borrarse (decisión 39).

## Centros
8. **Los centros son un árbol aparte del catálogo de cuentas.** Cada centro apunta a su superior, todos pueden recibir movimiento y la unidad de negocio es el nivel superior del árbol. Los totales suben por el árbol.
9. **Cada CeCo pertenece a un área responsable.** En un genérico, esa área es el dueño del gasto compartido.
10. **Tres tipos de CeCo**: específico (el gasto se queda ahí), genérico (se reparte con una regla) e institucional (por política no se reparte). Los ingresos van a CeBes.
11. **Un gasto directo va al CeCo propio del área**, sin genérico y sin regla.
12. **Un genérico sin regla queda centralizado**, para que un CeCo nuevo no trabe el cierre; el tablero lo avisa. Un específico o un institucional con regla es un error de catálogo.

## Reglas de distribución
13. **Una regla siempre reparte el 100 %.** Tiene dos tramos: primero los montos fijos y después el resto, partido en pedazos (decisión 43). Si un CeCo está en los dos tramos, sus partes se suman.
14. **Un gasto con varias formas de reparto es una sola regla con tramos**, no varias reglas.
15. **La misma regla se aplica dos veces**: al presupuesto de la cuenta cuando se aprueba y a lo real en cada cierre.
16. **La fotografía vale por ejercicio y tiene fecha de vigencia**, para poder cambiarla por período sin tocar lo ya cerrado.
17. **Con fijos, un monto que no alcanza para cubrirlos se rechaza** (por ejemplo, una nota de crédito): al cierre se avisa y se puede repartir a mano (decisión 45).

## Control y cierre
18. **El presupuesto controla, no bloquea**, y lo afecta solo lo contabilizado. Los compromisos o reservas (órdenes de compra) quedan fuera de la v1.
19. **Cada área se mide por lo ejecutado contra lo presupuestado**, por cuenta, del mes y acumulado. En un gasto directo es lo que cayó en sus CeCos contra lo que presupuestó en la cuenta; en uno compartido, su parte de lo real contra su parte del presupuesto, las dos por la misma regla.
20. **Si un gasto compartido se dispara, lo explica el dueño del genérico.**
21. **Las reglas se aplican al cierre del mes.** Mientras el mes está abierto, todo se recalcula; **al cerrar se guarda la foto del cierre**, que ya no se modifica.

## Alcance
22. **Entra seguro**: presupuesto por cuenta, árbol de centros, reglas, cierre y tablero por área.
23. **Entra solo si hay tiempo**: resultado por carrera (CeBe) y proyectos. Si entran proyectos, sus costos son solo los directos marcados con el proyecto.

## Modelo de datos
24. **Varias empresas, separadas en la base.** Cada empresa tiene su catálogo, sus centros, su presupuesto, sus reglas y su real, y la base (RLS) impide que una empresa vea los datos de otra: como en Maat, la firma lleva varias empresas.
25. **Las áreas son un catálogo propio de cada empresa, en varios niveles.** Cada área puede tener un área superior (Comercial agrupa a Ventas y Mercadeo) y los totales suben por ese árbol, aparte del árbol de centros: así el área no depende de cómo se ordenen los centros.
26. **Cada CeCo pertenece a exactamente un área, y el área sale del CeCo: no se digita en el asiento.** Así la suma de las áreas siempre cuadra con el total real.
27. **La foto del cierre guarda el área que tenía cada CeCo ese día**, para que reorganizar las áreas no reescriba un mes cerrado.
28. **Cualquier área, de cualquier nivel, puede tener CeCos y presupuestar líneas de detalle**, igual que los centros (decisión 8). El tablero de un área superior separa lo propio de lo que suma de sus sub-áreas.
29. **El presupuesto de un gasto compartido también se reparte** con la regla de su genérico, igual que lo real (decisión 15), para que cada área compare su parte del presupuesto contra su parte de lo real. Por eso esa línea de detalle dice de qué genérico es: sin ese dato no se sabe con qué regla partirla.
49. **Las áreas se identifican con un código y un nombre, como los catálogos de Maat.** El código es corto y no cambia (`TI` para Tecnología); el nombre se puede renombrar (decisión 39). Las plantillas nombran el área por su código, así renombrar un área no rompe la plantilla ni el año anterior (decisiones 35 y 36). Maat no tiene áreas, así que son siempre de Maat Presupuesto (decisión 39), pero siguen la misma forma que sus cuentas y centros.

## Permisos
30. **Todo se controla por permisos, y un rol es un juego de permisos dentro de una empresa.** Nada queda amarrado a una persona: cada acción (editar catálogos y reglas, capturar, aprobar y ajustar el presupuesto, cargar el real, cerrar el mes, ver el tablero) es un permiso, con un código al estilo de Maat (`presupuesto.aprobar`). La v1 trae dos roles: el analista de presupuesto, con todos los permisos, y el responsable de área, que consulta el presupuesto y el tablero de sus áreas y sub-áreas. Las pantallas preguntan por el permiso, nunca por el nombre del rol.
50. **Los usuarios de la v1 son propios de Maat Presupuesto, con la misma forma que los de Maat.** El login lo valida esta API; cuando sea el módulo de Maat, el login pasa a Maat cambiando un adaptador del borde, como «Traer de Maat» (decisión 37), sin tocar las pantallas ni el dominio.
51. **El login es igual al de Maat.** Las contraseñas se guardan con Argon2id; al entrar se entrega un token de acceso (JWT) que vence en 15 minutos y uno de refresco que dura 30 días, del que la base guarda solo el hash y que se puede revocar (`/auth/login`, `/auth/refresh`, `/auth/logout`). Sin acceso a la empresa la API responde 404, para no revelar que existe, y sin el permiso, 403. El MFA, el olvido de contraseña y el registro de intentos quedan fuera de la v1.
52. **Los permisos de los dos roles de la v1 (decisión 30).** El analista de presupuesto tiene los nueve: `catalogo.editar`, `reglas.editar`, `presupuesto.ver`, `presupuesto.editar`, `presupuesto.aprobar`, `presupuesto.ajustar`, `real.cargar`, `cierre.ejecutar` y `tablero.ver`. El responsable de área tiene `presupuesto.ver` y `tablero.ver`, solo de sus áreas y sub-áreas. Leer los catálogos solo pide acceso a la empresa. Los permisos y los roles van en una migración, porque toda base los necesita.
54. **La app guarda el token de acceso solo en memoria y el de refresco en una cookie HttpOnly, no en el `localStorage` como Maat.** El JavaScript de la página no puede leer esa cookie, así que un script malicioso no se lleva la sesión; la rotación con detección de reuso (decisión 51) queda como segunda barrera. La cookie es `Secure` y `SameSite=Strict`, va solo a `/api/auth` y dura 30 días; el login y el refresco la ponen sin devolver el refresco en el cuerpo, y el refresco y el logout la leen y rechazan un `Origin` que no sea el del sitio. Al arrancar, la app pide un refresco antes de mostrar nada; ante un 401 en una ruta de negocio rota una sola vez y reintenta, las llamadas que salen a la vez comparten esa renovación y las rutas `/auth/` nunca la disparan. Si la API rechaza el refresco, borra la cookie; si falla la red, la cookie se queda. Al salir, la API revoca la sesión y borra la cookie, y lo local siempre se limpia.

## Ciclo del presupuesto
55. **El ejercicio es el año calendario, de enero a diciembre.** Es el año del presupuesto de una empresa, uno por año: agrupa sus líneas, su aprobación (decisión 31), sus períodos (decisión 33) y sus cierres de mes (decisión 46), y su mes 1 es enero. Es el período fiscal normal en Honduras; si un cliente tuviera un año fiscal especial, se agregan fechas de inicio y fin como las de Maat, y «Traer de Maat» igual ubica cada asiento por su fecha.
61. **El ejercicio actual de una empresa es el del año calendario de hoy** (decisión 55); si todavía no existe, no hay ejercicio actual. Es el que trae `GET /empresas`, con su mes abierto y el estado de su presupuesto.
31. **El presupuesto se aprueba completo, una vez al año, no por área.** El original ya no se edita, los ejercicios anteriores se consultan como histórico en solo lectura, y lo que cambie después de aprobar entra como ajuste presupuestario.
59. **Mientras el ejercicio está en borrador, una línea se puede borrar** con sus montos, porque la captura a mano es para corregir (decisión 35). Desde que se aprueba ya no se borra nada: lo que cambie entra como ajuste (decisión 31). Por eso el usuario de la API puede borrar solo en las líneas, sus montos y los períodos, que se reemplazan mientras el ejercicio es borrador.
60. **Para aprobar, el ejercicio tiene que tener al menos una línea y sus períodos definidos**, de meses seguidos, sin traslaparse y cubriendo los 12 (decisión 33), porque al aprobar quedan fijos.
32. **En la v1 entran los dos tipos de ajuste**: traslados (mueven un monto entre líneas o meses sin cambiar el total) y aumentos o rebajas (cambian el total del año). Llevan motivo y fecha, y solo tocan meses abiertos. El tablero compara contra el vigente, y el original se sigue viendo.
33. **Los períodos los define cada empresa en cada ejercicio; el sistema no fija ninguna agrupación.** Hay opciones rápidas (mensual, bimestral, trimestral, cuatrimestral, semestral, anual) y rangos propios, siempre de meses seguidos, sin traslaparse y cubriendo los 12. Un ejercicio nuevo propone los del anterior, y al aprobar el presupuesto quedan fijos.
57. **Un período no lleva nombre: se muestra por sus meses** («Ene – Abr»), como los rangos de períodos de SAP. Las opciones rápidas de la decisión 33 solo generan los rangos, así que no hay nada que escribir ni un nombre que deje de corresponder a sus meses.
34. **La v1 presupuesta ingresos, costos y gastos**: toda cuenta de detalle de naturaleza INGRESO, COSTO o GASTO. En los ingresos la lectura va al revés (cobrar de más es bueno y cobrar de menos es lo que se explica); sale de una tabla por naturaleza, con los mismos umbrales. El resultado por CeBe sigue fuera (decisión 23).
35. **El presupuesto también se importa, con una plantilla que se descarga del sistema**, solo mientras el ejercicio está en borrador: `cuenta, descripcion, responsable, generico` (solo en gasto compartido) y los 12 meses. Cada archivo agrega sus líneas al borrador, así cada área manda el suyo, con vista previa y todo o nada (decisión 40); una línea repetida (misma cuenta, descripción y responsable) es un error. La captura a mano queda para corregir o agregar.
36. **La pantalla del presupuesto muestra, en solo lectura, el aprobado del año anterior**: por cuenta siempre y por línea cuando la línea ya existía (misma cuenta, descripción y responsable). La plantilla de importación lo trae lleno. Los reportes y exportaciones fuera del tablero no son parte de este proyecto.
66. **Una cuenta que tuvo presupuesto el año anterior aprobado y no tiene líneas este año sale igual en la pantalla**, en cero y con su anterior, para que se note que falta (decisión 36).
67. **El año anterior se filtra con los mismos permisos que el presupuesto**: cada usuario ve el anterior de las áreas y sub-áreas que `presupuesto.ver` le da (decisión 52). El responsable compara sus áreas contra sus áreas, y quien tiene todas las áreas ve el total de la empresa.

## Cómo entran los datos
37. **Maat Presupuesto maneja todo lo del presupuesto, y a Maat no se le cambia nada.** Para no tener la misma información dos veces, el catálogo, los centros y el real vienen de Maat, y aquí se guarda lo propio: tipo, área y regla de cada centro, bases y presupuesto. Va en dos pasos dentro de la v1. Primero por archivo, con las columnas de la importación de asientos de Maat más el centro (`comprobante, fecha, descripcion, cuenta, centro_costo, debe, haber` y, opcional, `descripcion_linea`). Después, un adaptador del borde lee de la API de Maat el catálogo, los centros y los asientos contabilizados, con un botón «Traer de Maat» junto a «Importar archivo»; el dominio no cambia.
38. **Lo que se repite cada mes es automático; a mano queda solo lo que decide una persona o lo que vive en otro sistema.** Con el segundo paso de la decisión 37, cada mes solo se revisa y se cierra: el real llega de Maat, y el reparto, la comparación y el tablero los calcula el sistema. El tipo, el área y la regla de cada centro se cargan una vez y se mantienen; el presupuesto, una vez al año, y las bases, unas veces al año.
39. **Los catálogos (cuentas, centros y áreas) entran la primera vez por archivo, con plantillas que se descargan del sistema**, con vista previa y todo o nada. Después se mantienen a mano: agregar, renombrar o inactivar, sin borrar. Con «Traer de Maat», las cuentas y los centros llegan de Maat y aquí se completa lo que Maat no tiene; las áreas son siempre de Maat Presupuesto.
40. **El archivo del real entra entero o no entra.** Si una fila tiene error no se carga ninguna: se corrige el archivo y se sube completo, para que el real del mes cuadre con el libro.
41. **Un archivo nuevo del mes abierto reemplaza completo al anterior**, que queda en el historial como reemplazado, con su fecha y quién lo subió. Un mes cerrado no acepta archivos.
62. **Del archivo del real se ignoran las líneas de cuentas de balance** (activo, pasivo y patrimonio), como hace SAP, que solo pasa a control de costos las cuentas de resultados. Son la contrapartida del asiento (bancos, proveedores): no son error, y la vista previa dice cuántas se ignoraron. Así el archivo se sube tal como sale de la contabilidad.
63. **Una fila del archivo con fecha de otro mes es un error.** El archivo es del mes abierto y uno nuevo lo reemplaza completo (decisión 41), así que mezclar meses borraría o metería datos de otro mes.
64. **El real de una línea sale de su saldo natural:** en un gasto o un costo es debe menos haber, y en un ingreso, haber menos debe. Así el real y el presupuesto tienen el mismo signo, y una nota de crédito resta sola.
65. **Una línea de una cuenta de resultados que está inactiva o que es de grupo es un error**, igual que una sin centro o con una cuenta o un centro que no existen. Es un gasto real: el catálogo se corrige antes de cargar (decisión 39), para que el real cuadre con el libro (decisión 40).
68. **Lo real se guarda línea por línea, como vino en el archivo**, no como un total por cuenta, centro y mes: el tablero abre un gasto y muestra los asientos que lo forman, y los totales se calculan al consultar (regla de oro 4).
69. **Lo real no se edita ni se borra.** Un archivo nuevo del mes deja al anterior como reemplazado con todas sus líneas, que se pueden consultar (decisión 41). La base garantiza una sola carga vigente por mes de cada ejercicio, y la API no tiene permiso de borrar en lo real.
70. **La cuenta y el centro de cada movimiento se amarran con llave foránea a `(empresa_id, codigo)`**, como en las líneas del presupuesto: la base garantiza que existen y que son de la misma empresa, y una cuenta o un centro con movimientos ya no se borra, solo se inactiva. La API sigue validando cada fila para dar el mensaje (decisión 65).
71. **Cada movimiento guarda el `debe` y el `haber` como vinieron y el `monto` con el signo del saldo natural** (decisión 64), calculado al cargar. Si después cambia la naturaleza de una cuenta, lo real ya cargado no cambia de signo.
72. **El historial de las cargas del real lo ve quien tiene `real.cargar`.** Cuenta los movimientos de todas las áreas, así que no es para el responsable, que ve lo real de sus áreas en el tablero (decisión 52).
73. **Lo real se carga aunque el presupuesto esté en borrador.** Lo real es lo que ya pasó, y el presupuesto controla, no bloquea.
74. **Un centro inactivo no recibe lo real**: es error, igual que una cuenta inactiva (decisión 65), y el catálogo se corrige antes de cargar.
75. **En el archivo del real, un debe o un haber vacío vale cero**, porque la contabilidad exporta vacío el lado que no se usa.
76. **El CSV del real se acepta en UTF-8 o en Windows-1252**, que es como Excel en español lo guarda; así las tildes y la ñ llegan bien.
77. **El archivo del real pesa como máximo 4 MB**, y si pasa de ahí la API lo dice con un mensaje claro: Vercel no recibe más de 4.5 MB en una petición.

## Reglas y bases
42. **Una regla por gasto.** Un genérico tiene una regla por cada gasto que recibe (energía, vigilancia, teléfono…): cada regla es de un genérico y una cuenta, con su fotografía y sus tramos, y sus montos fijos salen solo de ese gasto. Un gasto de un genérico sin regla queda centralizado (decisión 12, leída por gasto).
43. **El resto de una regla se parte en pedazos por porcentaje (suman 100)**, y cada pedazo va entero a un centro o se reparte según una base. El reparto de siempre es un caso de pedazos: por porcentaje, son pedazos que van enteros, y por inductor, un solo pedazo repartido por una base; por eso la regla solo tiene pedazos. Por ejemplo, después de los fijos, el 50 % a Administración y el 50 % entre las sucursales según los metros cuadrados. Un solo nivel: un pedazo no se vuelve a partir. Primero se parte el resto y después cada pedazo, las dos veces sin perder un centavo (decisión 5). Quien no lo necesita usa un solo pedazo.
44. **Las bases se guardan aparte y las reglas las usan.** Una base es una lista de números por destino con el nombre que le pone la empresa: el sistema no sabe qué representan. Vale desde un mes, como la fotografía, y entra por archivo con plantilla (`destino, valor` y el mes desde el que vale), con vista previa y todo o nada; se corrige a mano. Varias reglas usan la misma base, que se actualiza una sola vez, y una regla puede usar la base completa o solo algunos destinos. Los meses cerrados conservan su foto.
78. **El monto fijo de una regla es por mes**: el mismo cada mes que vale la regla, como en SAP, que lo reparte por período. Si cambia, es una versión nueva de la regla (decisión 79).
79. **Una regla o una base no se sobrescribe: cada cambio es una versión nueva**, con quién la hizo y cuándo, y vale desde un mes abierto. La anterior queda como reemplazada y se puede consultar, como las cargas del real (decisión 69); una corrección a mano de una base también es una versión nueva. Los meses cerrados no se tocan, porque ya tienen su foto (decisión 21).
80. **Un pedazo que se reparte por una base usa toda la base o solo algunos destinos** (decisión 44). Con toda la base, un destino que entra a la base recibe su parte desde ese mes sin tocar la regla; con algunos, solo cuando se cambia la regla.
81. **De una regla reciben los centros específicos y los institucionales.** Un genérico no recibe, para que el reparto no dé vueltas (de A a B y de B a A) y el cierre sea de una sola pasada; SAP lo resuelve repartiendo varias vueltas (ciclos iterativos), que quedan fuera de la v1. Un CeBe tampoco, porque es de ingresos.
82. **Los valores de una base son de cada ejercicio.** Si un mes no tiene valores, el cierre lo avisa y ese gasto queda en el genérico, como uno sin regla (decisión 12).
83. **Las reglas y las bases las edita quien tiene `reglas.editar`** (decisión 52): todo es por permisos (decisión 30), sin un permiso nuevo.
84. **Cada versión de una regla o de una base vale desde su mes hasta la siguiente.** Una versión nueva desde julio no toca la que ya había desde septiembre: vale de julio a agosto, como en SAP cada ciclo vale en su rango de períodos.
85. **Una regla es de una cuenta de gasto o de costo, de detalle y activa.** Los ingresos no se reparten: van a los CeBe (decisión 10).
86. **Una versión nueva solo acepta centros activos**, el genérico y los que reciben, como lo real (decisión 74).
87. **Las reglas y las bases las ve quien tiene `reglas.editar` o `tablero.ver`, filtradas por sus áreas.** Cada usuario ve las reglas que le reparten algo a las áreas y sub-áreas que esos permisos le dan, completas, con los porcentajes de todos, para que el responsable entienda por qué le tocó su parte; y las bases que incluyen a sus centros. Es el mismo filtro del año anterior (decisión 67): quien tiene todas las áreas ve todo.
89. **Una versión de una base no puede tener todos sus valores en cero**: se rechaza al guardarla, porque al cierre no habría con qué repartir.
90. **En el archivo de una base, un valor vacío es un error de su fila**: en una base, un número que falta suele ser un olvido, no como en el real, donde el lado que no se usa viene vacío (decisión 75).
91. **Quién recibe de una regla (decisión 81) y qué cuentas se reparten (decisión 85) son funciones del dominio**, y la API solo las llama (decisión 88). El CeBe es un tipo de centro del dominio: no recibe de una regla, y su movimiento se queda donde cayó, porque los ingresos no se reparten (decisiones 10 y 85).
92. **Una base la ve el responsable si alguno de sus centros aparece en ella, aunque su valor sea cero**: ese cero le explica por qué no le tocó nada (decisión 87).
93. **Qué reglas y bases ve un responsable se decide con las versiones vigentes de la base, no con las reemplazadas**: una versión reemplazada ya no reparte, y las vigentes de todos los meses del ejercicio bastan para no esconderle una regla que le reparte (decisiones 79 y 87).
94. **Una base sin ninguna versión en el ejercicio no la ve el responsable**: todavía no le reparte a nadie. Quien tiene todas las áreas sí la ve (decisión 87).

## Cierre y tablero
45. **Un monto que no alcanza para los fijos (decisión 17) se avisa, pero no bloquea el cierre.** Antes de cerrar se puede repartir a mano, con motivo; si se cierra sin repartir, queda centralizado en el genérico, como uno sin regla (decisión 12), y lo explica su dueño.
46. **Los meses se cierran en orden**: solo se cierra el mes abierto más antiguo. Un mes cerrado no se reabre (decisión 21); lo que aparezca después entra en el mes abierto.
47. **Los umbrales de la lectura los configura cada empresa.** De inicio: sobregiro arriba del 100 % de lo presupuestado, subejecución abajo del 90 % y dentro entre los dos. En la v1 valen para todas las cuentas de la empresa, y la lectura la calcula una función pura que recibe los dos umbrales.
95. **Un mes se cierra solo con el presupuesto del ejercicio aprobado**: sin presupuesto aprobado no hay contra qué medir a nadie (decisiones 19 y 31).
96. **Un mes se cierra solo con lo real del mes cargado**: sin carga, el cierre se rechaza, para que nadie cierre un mes en cero por olvido.
97. **El presupuesto de cada mes se reparte con la versión de la regla de ese mes, igual que lo real, y los dos quedan en la foto al cerrar**: así cada área compara su parte del presupuesto con su parte de lo real por la misma regla (decisiones 15, 19 y 84). El «cuando se aprueba» de la decisión 15 dice qué presupuesto se reparte, no cuándo se calcula.
98. **El reparto a mano antes de cerrar (decisión 45) queda para el final de la v1, si hay tiempo**: sin él, el cierre avisa y deja en el genérico el monto que no alcanza para los fijos, como ya dice la 45.
99. **La foto del cierre guarda el área que tenía cada centro el día del cierre**: si después un centro pasa a otra área, el tablero de un mes cerrado no cambia (decisión 21).
100. **Con presupuesto cero no hay porcentaje, y la lectura sale de lo real**: si lo real es mayor que cero, en un gasto o un costo es sobregiro, porque nada de eso estaba presupuestado, y en un ingreso es mayor ingreso (decisión 101); si es cero o menos, es dentro. El porcentaje se muestra vacío y la diferencia en dinero sí, como en SAP, QuickBooks y NetSuite (decisión 47).
101. **Los ingresos tienen sus propias palabras en la lectura**: arriba del umbral es mayor ingreso, abajo es menor ingreso, que es el que se explica, y entre los dos es dentro (decisión 34). Así cada lectura tiene un solo color en la pantalla. SAP y NetSuite no usan palabras: pintan la diferencia según el tipo de cuenta, que es la misma tabla por naturaleza.
102. **Un pedazo que ese mes no tiene con qué repartir es como una base sin valores**: si sus destinos no están en la versión del mes o están todos en cero, el monto queda en el genérico con el aviso de base sin valores y lo explica su dueño (decisión 82). Un destino que no está en la versión de ese mes no recibe nada.
103. **Un monto que en el mes suma cero no deja fila en la foto ni aviso**: un cargo y su reverso, o una línea del presupuesto en cero ese mes, no tienen nada que repartir, y un aviso de que L 0.00 no alcanza para los fijos no lo tiene que explicar nadie (decisión 45).
104. **Los umbrales se guardan en cada empresa, con 100 y 90 de inicio, y se fijan una vez, como el perfil de tolerancia de SAP**: se configuran al dar de alta la empresa y casi no cambian, así que la pantalla para cambiarlos queda para el final de la v1, si hay tiempo; mientras, se cambian directo en la base (decisión 47).
105. **El tablero se ve hasta el mes abierto, y el período y el acumulado llegan hasta el mes elegido**: un mes sin real todavía saldría en subejecución sin serlo. El período cuenta lo que va de él hasta ese mes y el acumulado va de enero a ese mes, como el plan contra real de SAP hasta el último mes con real (decisión 7).
106. **La variación es lo real menos lo presupuestado, con el mismo signo en todas las cuentas**: «+» es que lo real pasó lo presupuestado y «−» que se quedó corto. Si es bueno o malo lo dice la lectura con su color, como en SAP, donde la variación es real menos plan (decisiones 47 y 101).
107. **Cada área lleva un total por naturaleza (ingresos, costos y gastos), con su variación y su lectura, y ninguno que sume ingresos con gastos**: eso sería el resultado del área, que queda fuera de la v1 (decisión 23), y su porcentaje no diría nada. En un área superior, lo propio va aparte de lo que suman sus sub-áreas (decisión 28).
108. **El tablero se ve solo con el presupuesto del ejercicio aprobado**: como en el cierre (decisión 95), un borrador todavía cambia y daría lecturas que no valen, y sus períodos se fijan recién al aprobar (decisión 60). Antes de aprobar, la API lo rechaza con su motivo.
109. **Un área superior muestra lo propio y el total con sus sub-áreas**: el total es lo propio más todo lo de abajo, por naturaleza, con su variación y su lectura, como el total de un grupo de centros en SAP (decisiones 25, 28 y 107). Cada sub-área sale además como su propia área.
110. **Cada aviso trae mes, período y acumulado, como una cuenta**: lo que se quedó en un genérico un mes sigue pesando en el acumulado, y su dueño tiene que ver de dónde sale aunque ese mes no haya pasado nada (decisiones 12, 20 y 105). SAP también lo deja en el centro que lo recibió, en su reporte del mes y del acumulado.

## Infraestructura
48. **El sitio y la API van en Vercel, en el mismo dominio, y la base en PostgreSQL gestionado de Azure.** Vercel sirve el Flutter web y FastAPI como función con Python 3.12, mientras que las funciones de Azure Static Web Apps llegan solo a 3.11. La base es un servidor flexible B1MS de la cuenta de estudiante, gratis el primer año, en una de las regiones que esa cuenta permite, y guarda solo datos ficticios.
53. **Los datos de demo van en una semilla, no en las migraciones.** Una migración corre en toda base, también en la de una empresa real; la semilla (`scripts/semilla_demo.py`, como la de Maat) crea la Empresa Demo y sus usuarios ficticios, se puede correr dos veces sin duplicar, fuera de desarrollo pide un permiso explícito, toma la contraseña solo de una variable de entorno y un test del CI la corre sobre la base migrada.
88. **La API tiene la estructura de Maat**: las rutas, los esquemas y la configuración en sus carpetas, como en Maat, y las direcciones bajo `/api/v1`, para que el futuro módulo encaje en Maat sin rehacerse. De Maat se copian las carpetas del borde, no sus servicios: las reglas siguen en `presupuesto/`, sin FastAPI, sin base y sin HTTP, y un test falla si el dominio importa alguno de los tres.
