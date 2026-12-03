# Dashboard BMR · Business Monthly Review

Dashboard de una sola página (`index.html`) con el BMR alimentado desde un **Excel en línea de OneDrive** (ver sección más abajo) y las reuniones conectadas al tablero de Monday.

## Qué hace

- **Captura** – una tarjeta por área (Gastos de viaje, Cuentas por pagar, EMEA, Master Data, Activos fijos, Tesorería, Consolidación, Contabilidad, Collections, Cash App, Otros negocios, Billing), agrupadas por P2P/T&E, R2R y O2C. Los gerentes editan `Status`, `Mes`, **Highlights**, **Challenges**, **Operating Results** y **Solutions & Improvements**; cada cambio se guarda en Monday al salir del campo.
- **Diapositiva gerencial** – una lámina 16:9 de 4 columnas (01 Highlights, 02 Challenges, 03 Operating results, 04 Solutions & improvements) que se arma sola con lo capturado, con el filtro de mes. Se puede **descargar en PowerPoint** o imprimir a PDF.
- **Logos IBM y CEMEX** – aparecen arriba a la derecha en las dos láminas, en pantalla, PDF y PowerPoint. Van incrustados (base64) en `index.html`, sin archivos de imagen aparte. Se extrajeron de las imágenes de la página FARO; si tienes los logos oficiales en PNG, reemplaza las constantes `LOGO_IBM` y `LOGO_CEMEX` al inicio del `<script>` (usa data URI `data:image/png;base64,...`).
- **Lámina de indicadores** – segunda lámina con 5 KPIs y 4 gráficas que salen de los datos del tablero: estado por frente (P2P/R2R/O2C), distribución por estado, % de campos diligenciados y estado por mes. En el PowerPoint descargado las gráficas son **nativas** (clic derecho → Editar datos), no imágenes.
- **Columnas numéricas** – si agregan al tablero una columna de tipo *Numbers* (por ejemplo "Payment applications" o "SLA %"), la primera se grafica automáticamente por área en lugar de "Estado por mes". Sin cambios de código.
- **Revisión de redacción** – cada campo de la pestaña Captura tiene un botón **✓ Revisar redacción**. Detecta el idioma (español o inglés) y marca errores de ortografía, gramática y puntuación con sugerencias. El gerente aplica una sugerencia o **todas**; la corrección se guarda en Monday por el mismo autoguardado y el campo se vuelve a revisar. Usa [LanguageTool](https://languagetool.org): por defecto el servicio público (`api.languagetool.org`, con límites de uso). **El texto del campo se envía a ese servicio**, por eso se pide confirmación la primera vez; para información sensible, apunta en *Configuración* a un servidor LanguageTool propio (campo "URL del corrector").
- **Redactar con IA** – cada campo tiene un botón **✨ Redactar con IA**. El gerente escribe unas notas sueltas, pulsa el botón y el dashboard **copia al portapapeles un prompt ya armado** (campo, área, mes, idioma activo y las notas, con la instrucción de no inventar datos). La respuesta se pega de vuelta en el campo y luego se puede pasar el corrector de ortografía. Es un paso manual: no hay API para conectarlo en automático, y el dashboard no envía el texto a ningún servicio.
  - Cada campo tiene dos botones: **✨ Redactar con IA** (usa el asistente elegido en *Configuración → Asistente de redacción*) y **✨ Redactar con ICA**, que copia el prompt y abre directamente el asistente de redacción de IBM Consulting Advantage. Si ICA da "Unauthorized", la persona no tiene sesión o acceso: debe usar el otro botón.
  - El asistente por defecto es **Solo copiar el prompt**, que no abre ninguna página. También hay **Asistente ICA (IBM)**, **Microsoft Copilot** y **Otro enlace** con una URL propia. La elección se guarda por navegador.
- **Reuniones** – pestaña conectada al tablero *Managers Meeting* de Monday (ID `18441411063`, cambiable en *Configuración → Board ID de Reuniones*). Incluye cuatro vistas: **Tablero Kanban**, **Resumen Ejecutivo & Pendientes**, **Agenda próxima reunión** y **Calendario**.
  - **Agregar temas (todos los managers):** la barra superior permite escribir un tema y elegir **Responsable** (cada manager o **Todos**; "＋ Otro responsable…" agrega uno nuevo), **Estado** (Pendiente / Realizado / Con bloqueante) y **Criticidad** (Alta / Media / Baja). La **fecha de creación** la registra Monday y se muestra en cada tarjeta; Monday también guarda quién creó el tema. Las etiquetas nuevas se crean solas en Monday al guardar.
  - **Columnas necesarias:** *Responsable* y *Criticidad* deben ser columnas de tipo **Dropdown** o **Status**; si faltan, el botón **Crear columnas en Monday** las crea como Dropdown. Los estados Pendiente / Con bloqueante / Realizado se reutilizan si ya existen equivalentes (Working on it, Stuck, Done).
  - **Agenda próxima reunión:** lista de **bloqueantes** y **pendientes** abiertos, ordenados por criticidad y fecha, con la fecha de la próxima reunión (miércoles) y un aviso si cae en festivo. Se puede copiar o imprimir.
  - **Calendario:** vista mensual con festivos de **Colombia en rojo** y de **México en morado**, el día de reunión y las fechas compromiso. Los festivos se calculan por reglas (Ley Emiliani en Colombia; Art. 74 LFT en México; Jueves y Viernes Santo de México son tradicionales, no oficiales). No incluye puentes ni cambios por decreto.
  - **Conexión flexible de campos de Monday:** detecta automáticamente las columnas agregadas en el tablero:
    - **Comentario de lo visto por reunión / Minuta / Notas** (`notes`, `long_text` o `text`).
    - **Resumen ejecutivo** (`summary`, `long_text` o `text`).
    - **Pendientes que quedaron / Acuerdos** (`pendientes`, `long_text` o `text`).
    - **Fecha compromiso** y **Fecha de reunión**.
    - **Responsable** y **Tipo / Categoría**.
    - **Campos adicionales personalizados** que se agreguen en Monday.
  - **Resumen Ejecutivo por Reunión:** vista ejecutiva consolidada para directores y gerentes que agrupa los comentarios de lo visto por reunión, síntesis ejecutiva, comparativo con reuniones anteriores y selector de fecha para consultar el histórico.
  - **Pendientes que quedaron:** tabla interactiva con filtros rápidos (Todos, Vencidos, Próximos 7 días, Bloqueados, Sin responsable) con estado, responsable, fecha límite y acuerdos/comentarios.
  - **Copiar informe ejecutivo / Imprimir:** copia al portapapeles un informe consolidado listo para enviar por correo/Teams o imprimir en PDF.
  - **Panel ejecutivo:** indicadores de abiertos, vencidos, próximos 7 días, bloqueados, sin responsable y hechos.
  - **Alertas "Para recordar en la próxima reunión":** vencidos, vencen en 7 días, bloqueados, sin responsable, sin fecha y sin movimiento en más de 14 días. La pestaña muestra una insignia roja con los urgentes aunque estés en otra pestaña. Las tarjetas vencidas se marcan en rojo y las próximas en ámbar.
  - **Actualización:** lo que cambies en Monday aparece solo en máximo 60 s, o al pulsar **Actualizar**.
  - **Historial y cierre de reunión:** al terminar la reunión, el botón **Cerrar reunión** agrega en Monday una nota (`[BMR-REU fecha] estado, responsable, fecha compromiso, comentario de lo visto, resumen ejecutivo y pendientes`) a cada elemento abierto.
  - **Reunión anterior:** el panel del mismo nombre lee esas notas y muestra, desde la última reunión cerrada, qué **sigue pendiente** (con lo que se anotó entonces), qué se **resolvió** y qué es **nuevo**. También se incluye en **Copiar resumen**. La información queda guardada en Monday, no en el navegador, así que no se pierde al cambiar de equipo. Si hay varias columnas de fecha, se usa la que tenga "compromiso", "límite", "vence" o "entrega" en el título.  - **Recordatorio de los miércoles:** los miércoles, al abrir la pestaña, aparece un aviso con el número de pendientes. El botón **Recordatorio semanal** descarga un archivo de calendario (`.ics`) con un evento repetido cada miércoles a las 10:00 y una alarma 15 minutos antes; se abre con Outlook, Google Calendar o Apple Calendar, y la hora se cambia allí.  - Los recordatorios que llegan por notificación o correo los envía Monday con sus automatizaciones; el dashboard solo avisa mientras está abierto.- **En línea** – relee Monday cada 60 s (si nadie está escribiendo), así varios gerentes ven los cambios de los demás.
- **Español / English** – el botón **EN / ES** del encabezado cambia la interfaz, los títulos y las gráficas de la diapositiva y del PowerPoint. El texto que escriben los gerentes (nombres de área, Highlights, Challenges, etc.) se traduce **en ambos sentidos (ES ⇄ EN) solo para mostrarlo**: se detecta el idioma de cada texto y solo se traduce si es distinto al de la interfaz. Usa el Translator API y el Language Detector integrados del navegador (Chrome/Edge recientes; el texto no sale del equipo). Si el navegador no tiene el detector, se usa una heurística simple por palabras. La traducción nunca se guarda en Monday. En **Captura** se muestra en un recuadro azul de solo lectura (🌐) debajo de cada campo, sin tocar el texto que editas. La primera vez, el botón **🌐 Activar traducción** del encabezado descarga el idioma en el navegador. El idioma elegido se recuerda en el navegador.

## Excel en línea para el BMR (OneDrive)

El BMR (pestañas **Captura** y **Diapositiva gerencial**, con la lámina de indicadores y el PowerPoint) usa como fuente un **Excel en línea de OneDrive**, leído y escrito en vivo con **Microsoft Graph**. Mural queda solo para las reuniones y ya no forma parte del dashboard. La pestaña **Reuniones** sigue usando Monday.

- **Formato del Excel:** primera hoja, una fila por área y mes, con las columnas `Grupo`, `Área`, `Gerente`, `Status`, `Mes`, `Highlights`, `Challenges`, `Operating Results` y `Solutions & Improvements` (ejemplo: `BMR-control.xlsx`). La tabla puede empezar en cualquier celda. Los valores de *Status* son `Working on it`, `Done` o `Stuck`.
- **En línea:** el dashboard relee el Excel cada 60 s (si nadie está escribiendo) y cada cambio hecho en **Captura** se escribe en la celda correspondiente del Excel al salir del campo. Lo que se cambie en el Excel aparece en el dashboard, y viceversa.
- **Inicio de sesión:** OAuth 2.0 con código de autorización y **PKCE**; cada persona entra con su cuenta de Microsoft de IBM. El token se renueva solo y se guarda únicamente en el navegador de cada persona.
- **Requisitos (una sola vez, por el administrador o quien tenga permisos en Entra ID):**
  1. En <https://entra.microsoft.com> → *Registros de aplicaciones* → *Nuevo registro*. Tipo de cuenta: solo este directorio.
  2. En *Autenticación* → *Agregar plataforma* → **Aplicación de página única (SPA)** y agrega como Redirect URI la dirección exacta del dashboard (con `servir.ps1`: `http://localhost:8080/index.html`).
  3. En *Permisos de API* → Microsoft Graph → **Delegados**: `Files.ReadWrite.All` y `User.Read` (`offline_access` se concede al iniciar sesión). Si IBM lo exige, pedir el consentimiento del administrador.
  4. Compartir el **Application (client) ID** (no es secreto) con los gerentes; lo pegan en *Configuración* junto con el enlace del Excel y pulsan **Iniciar sesión con Microsoft**.
- **Enlace del Excel:** el valor por defecto es el enlace de edición de OneDrive. Si Graph no lo resuelve, usa el enlace de *Compartir → Copiar vínculo*.
- **Limitación:** el inicio de sesión no funciona abriendo `index.html` con doble clic (`file://`); debe servirse por `https` o `http://localhost`. Para probar en tu equipo, usa `Abrir dashboard.cmd` (o `servir.ps1`).
- **Edición simultánea:** si dos personas editan la misma celda a la vez, gana el último guardado. Cada área es una fila distinta, por lo que normalmente no hay choques.
- **Sin app de Entra ID: archivo de OneDrive sincronizado en el PC (recomendado si no tienes permisos).** Pulsa **Vincular archivo de OneDrive** y elige el `.xlsx` dentro de tu carpeta de OneDrive (por ejemplo `C:\Users\<tú>\OneDrive - IBM\...`). El navegador (Edge o Chrome) recuerda el archivo y el dashboard lo relee solo cada 60 s. Los cambios hechos en el Excel en línea llegan al PC con la sincronización de OneDrive (normalmente segundos). Requisitos: el archivo debe estar descargado en el equipo (clic derecho → *Mantener siempre en este dispositivo*), y el dashboard debe abrirse en Edge o Chrome. Es **bidireccional**: lo que se escribe en las tarjetas de Captura se guarda en ese `.xlsx` (OneDrive lo sube al Excel en línea) y lo que se cambia en el Excel en línea baja al PC y se relee cada 60 s. Al vincular, el navegador pide permiso de **escritura**: acéptalo. Cierra el archivo en Excel de escritorio mientras editas desde el dashboard, para que no esté bloqueado. Si el navegador pide permiso al reiniciar, pulsa de nuevo el botón.
- **Importar Excel (respaldo):** **Importar Excel** carga un `.xlsx` descargado de OneDrive y lo guarda en el navegador. En ese modo no hay sincronización: lo que se edite en el dashboard no vuelve al Excel.
- **Control por gerente:** en **Captura**, sobre las tarjetas hay un chip por gerente con su avance (`2/4 completas`) y borde verde cuando todas sus áreas tienen los 4 campos. Al pulsarlo se filtran las tarjetas; cada tarjeta muestra `n/4` o **✓ Completo**. El botón **Redactar con ICA** sigue en cada campo.
- **Excel por gerente:** el botón **Descargar Excel por gerente** genera un `.xlsx` (hojas *Datos* y *Resumen por gerente*) con lo que hay cargado en ese momento. Es solo un reporte.
- **Monday:** sigue disponible eligiéndolo en *Configuración → Fuente de datos*.

## Uso

1. Abre `index.html` (doble clic, o publícalo en GitHub Pages / servidor interno).
2. **BMR (Excel):** ejecuta `Abrir dashboard.cmd`, pega en *Configuración* el enlace del Excel y el Client ID, pulsa **Iniciar sesión con Microsoft**, elige el mes y pasa a **Diapositiva gerencial**.
3. **Reuniones (Monday):** pega tu **token personal de Monday** en *Configuración* (Avatar → Developers → My access tokens). Se guarda solo en tu navegador y respeta tus permisos sobre el tablero.

## Notas

- Para Reuniones (y para el BMR si eliges Monday como fuente), los gerentes deben tener permiso de edición en el tablero de Monday.
- Las columnas se detectan por su título (`Status`, `Mes`, `Person`, `Highlights`, `Challenges`, `Operating Results`, `Solutions & Improvements`). Si se renombran en Monday, hay que ajustar `FIELDS` en `index.html`.
- Cada línea del texto (Enter) se muestra como una línea en la diapositiva.
- La descarga de PowerPoint usa la librería PptxGenJS 3.12.0, incluida en el repositorio como `pptxgen.bundle.js` (no depende de ningún CDN). **Hay que subir ese archivo junto a `index.html`**, o el botón de PowerPoint no funcionará.

## Seguridad

- **Sin secretos en el código.** No hay tokens ni claves en `index.html`. El token de Monday lo pega cada persona y queda solo en el `localStorage` de su navegador.
- **Política de contenido (CSP)** en el `<head>`: solo se permiten scripts propios (sin dominios externos) y conexiones a `api.monday.com` y `api.languagetool.org`. Si usas un LanguageTool propio, agrega su dominio en `connect-src`.
- **Librería local.** PptxGenJS 3.12.0 viaja en el repositorio (`pptxgen.bundle.js`), sin CDN. No lleva atributo `integrity` porque el navegador lo bloquea al abrir el archivo con doble clic (`file://`), y al ser del mismo repositorio no aporta protección adicional. Su huella SHA-384 es `Cck14aA9cifjYolcnjebXRfWGkz5ltHMBiG4px/j8GS+xQcb7OhNQWZYyWjQ+UwQ` por si seguridad quiere verificar que coincide con la versión oficial 3.12.0.
- **Texto escapado.** Todo valor que viene de Monday se escapa antes de pintarse en pantalla (`esc()`), y el estado solo se usa como clase si es uno de los valores permitidos.
- **Envío de texto a terceros.** LanguageTool público recibe el texto del campo, y por eso se pide confirmación. Para información confidencial, usa un servidor propio. La redacción con IA no envía nada: solo copia el prompt al portapapeles.
- **Traducción local.** Usa el traductor integrado del navegador; el texto no sale del equipo.
- **Pendiente de revisión por IBM.** Las normas internas de IBM (por ejemplo, clasificación de datos, uso de CDN externos o de servicios de terceros) deben validarse con el equipo de seguridad del proyecto. Este documento no las sustituye.

