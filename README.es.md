<p align="center"><img src="https://app.oryksa.com/static/oryksa_logo.png" width="300" alt="ORYKSA"></p>

# SDK de TV de ORYKSA para Roku

[![English](https://img.shields.io/badge/English-30363d?style=for-the-badge)](README.md) [![Português](https://img.shields.io/badge/Portugu%C3%AAs-30363d?style=for-the-badge)](README.pt.md) [![Español](https://img.shields.io/badge/Espa%C3%B1ol-0891b2?style=for-the-badge)](README.es.md) [![Français](https://img.shields.io/badge/Fran%C3%A7ais-30363d?style=for-the-badge)](README.fr.md)

SDK oficial para Roku de **ORYKSA AI Employees**: la IA que cualquier canal Roku puede añadir, manejada solo con el mando (flechas, OK, Atrás), con letra grande y un foco que se ve desde el sofá. Componentes SceneGraph nativos escritos en BrightScript, sin web view. Los textos, las voces, las reglas y los botones vienen de tu cuenta ORYKSA; el SDK solo dibuja piezas genéricas. Se comporta como los SDK de TV de ORYKSA para Flutter y Android.

* Documentación: https://developer.oryksa.com/es/sdks
* API: `https://api.oryksa.com/v1`

> **Estado de la 1.0.0.** La lógica pura está probada fuera del aparato (`npm test`), todos los `.brs` y `.xml` pasan el compilador BrighterScript, y el canal de demostración funciona de principio a fin en un simulador SceneGraph de la comunidad. **Todavía no se ha ejecutado en un Roku real.** Lo que falta probar, y cómo, está en [NAO-PROVADO.md](NAO-PROVADO.md) (en portugués).

## Qué incluye

* **Presentadora** (`OryksaPresenter`): la IA habla en pantalla con la voz del idioma de quien mira, elegida por el servidor, y subtítulos grandes. Las frases que ya dijo se guardan en el aparato, para que el servidor no tenga que hacer la misma voz otra vez.
* **Panel de asistente** (`OryksaAssistant`): una conversación con la IA para el mando. Las preguntas, los botones, las reglas y todos los textos vienen del servidor en el idioma elegido. Para escribir usa el teclado de Roku.
* **Voz por el móvil** (`OryksaPhoneVoice` y `OryksaPairingCard`): la TV muestra un código QR y un código corto, el móvil abre la página de ORYKSA y lo que la persona dice llega a tu canal como texto.
* **`ai`** en `OryksaTv`: tus propias tareas de IA (instrucciones y entrada; sale texto o JSON), por ejemplo para moderar o clasificar.

## Instalar

**Copiar los componentes** (lo más sencillo): copia `lib/components/` en la carpeta `components/` de tu canal, con las mismas rutas (`components/Oryksa*.xml`, `components/Oryksa*.brs` y `components/oryksa/*.brs`).

**O cargar la biblioteca de componentes**: `npm run package` genera `dist/oryksa-tv-roku-lib-1.0.0.zip` (manifest `sg_component_libs_provided=OryksaTV`). Alójalo en HTTPS y cárgalo con un nodo `ComponentLibrary` antes de crear las piezas:

```xml
<ComponentLibrary id="OryksaTV" uri="https://cdn.example.com/oryksa-tv-roku-lib-1.0.0.zip" />
```

Espera a que su `loadStatus` sea `ready`. Cargarlo como biblioteca todavía no está probado en un Roku real (ver NAO-PROVADO.md).

## Empezar

```brightscript
' En el init() de tu Scene (render thread).
m.tv = CreateObject("roSGNode", "OryksaTv")
m.tv.chatToken = "oryk_pub_..."   ' el token PÚBLICO del chat de tu negocio, o m.tv.clientToken de tu servidor
m.tv.locale = "es-ES"             ' el idioma de tu pantalla; por defecto el del aparato

' 1. La presentadora: ponla encima de tu pantalla (último hijo, para que quede delante).
m.presenter = CreateObject("roSGNode", "OryksaPresenter")
m.presenter.tv = m.tv
m.top.appendChild(m.presenter)
m.presenter.callFunc("say", {text: "¡Bienvenidos! Soy vuestra presentadora."})
m.presenter.callFunc("say", {text: "El tema de hoy: viajes.", voice: false})   ' solo subtítulos, sin sonido
m.presenter.callFunc("sayGenerated", {instructions: "Anuncia la siguiente ronda en una frase corta.", input: "Ronda 2"})
m.presenter.observeField("started", "onHostStarts")   ' baja tu música o tu vídeo
m.presenter.observeField("ended", "onHostEnds")

' 2. El panel de asistente (Atrás lo cierra).
m.panel = CreateObject("roSGNode", "OryksaAssistant")
m.panel.tv = m.tv
m.panel.presenter = m.presenter          ' ella lee las respuestas cuando el servidor lo permite
m.panel.observeField("closed", "onPanelClosed")   ' quítalo y devuelve el foco
m.top.appendChild(m.panel)
m.panel.setFocus(true)

' 3. El móvil como micrófono.
m.phone = CreateObject("roSGNode", "OryksaPhoneVoice")
m.phone.tv = m.tv
m.phone.observeField("text", "onViewerSaid")        ' cada texto que la persona dijo
m.card = CreateObject("roSGNode", "OryksaPairingCard")
m.card.phoneVoice = m.phone                          ' empieza el emparejamiento y muestra el QR
m.top.appendChild(m.card)

' 4. Una tarea de IA tuya: la respuesta llega a m.tv.aiResult ({id, ok, text, json, error}).
m.tv.observeField("aiResult", "onAiResult")
m.tv.callFunc("ai", {instructions: "¿Este apodo es adecuado? Responde sí o no.", input: "nick123"})
```

## Interacciones

* Cada frase de la presentadora se cobra según la tabla de costes de interacción de ORYKSA cada vez que la dice o la muestra (por cada trozo de hasta 600 caracteres), también la frase repetida y la frase solo con subtítulos: la frase con voz al precio de voz y la frase solo con subtítulos al precio de texto. El número exacto viene en la cabecera `X-ORYKSA-Interactions-Spent`, y una frase que el servidor no contó no aparece.
* Para eso el SDK llama a `POST /v1/client/tts` en TODAS las frases, también en la que el aparato ya tiene (entonces manda `"cached": true` y el `"voice_rev"`, y el servidor la cobra sin hacer la voz otra vez) y en la de solo subtítulos (`"voice": false`).
* La frase solo aparece o suena cuando `X-ORYKSA-Interactions-Spent` es 1 o más. Sin la cabecera, o con 0, no aparece nada, el campo `error` de la presentadora recibe el código `not_counted` y ella se detiene en ese trozo. `402 interactions_exhausted` también la detiene.
* Cada texto oído en el móvil, cada respuesta del chat y cada respuesta de `ai` también se cobran según la tabla de costes de interacción.
* El campo `speech` de la presentadora dice qué respondió el servidor a cada frase (`interactionsSpent`, `voiceStatus`, `voiceRev`, `bytes`), para tus registros.

## Sesión (nunca la clave secreta en un canal)

* **Sin servidor propio**: pon en `chatToken` el token público del chat de tu negocio (ORYKSA > Conectores > Chat del sitio). El SDK abre una sesión pública (`POST /v1/public/sessions` con `platform` `roku` y `app_id`, por defecto el id del canal). Cuando el negocio limita su chat, tiene que autorizar tu canal. El `app_id` filtra pero no es una protección fuerte (se puede imitar).
* **Con tu servidor** (la protección fuerte): tu servidor llama a `POST /v1/sessions` con la clave secreta y da al canal el token de sesión `oryk_cs_...`: ponlo en `clientToken`. Cuando caduca, el SDK pone `tokenNeeded` a true y espera `tokenWaitMs` un `clientToken` nuevo.
* Guarda el `conversationId` en el aparato (registry) para mantener la conversación entre arranques.

## Idiomas y textos

El servidor de ORYKSA elige la voz y los textos para el locale (`GET /v1/client/agent?locale=`, bloque `tv`). Hay voces nativas para pt-BR, pt-PT, es-ES, es-419, fr-FR, de-DE, en-US y en-GB, y los demás idiomas usan la voz de inglés de EE. UU. Cambiar `m.tv.locale` vuelve a leer los textos. Cuando el servidor no responde, las piezas siguen funcionando con textos cortos en inglés.

## El mando

* Mientras habla, la presentadora tiene el foco: OK y Atrás la detienen y el foco vuelve adonde estaba. Con `remoteSkips` en false nunca toma el foco: llama entonces a `m.presenter.callFunc("handleKey", {key: key, press: press})` desde tu `onKeyEvent`.
* En el panel, izquierda y derecha recorren los botones, arriba y abajo van a los mensajes (y los desplazan), OK pulsa, Atrás cierra.
* El botón "Escribir un mensaje" del panel abre el teclado de Roku. Solo su botón Enviar envía; Atrás lo cierra sin enviar.
* En Roku el micrófono es el móvil: este SDK no usa un micrófono de la TV.

## Campos principales

| Nodo | Entrada | Salida | Funciones |
|---|---|---|---|
| `OryksaTv` | `chatToken`, `clientToken`, `locale`, `appId`, `conversationId`, `customerName`, `baseUrl`, `timeoutMs`, `cacheRoot`, `simulated` | `config`, `configError`, `aiResult`, `tokenNeeded` | `loadConfig`, `markConfigStale`, `ai`, `getText` |
| `OryksaPresenter` | `tv`, `remoteSkips`, `showWhenIdle`, `screenWidth`, `screenHeight`, colores | `phase`, `busy`, `line`, `text`, `started`, `ended`, `error`, `speech`, `generated` | `say`, `sayGenerated`, `stopSpeaking`, `handleKey` |
| `OryksaAssistant` | `tv`, `presenter`, `phoneVoice`, `appContext`, `sidePanel`, `screenWidth`, `screenHeight`, colores | `closed` | `closePanel`, `sendMessage` |
| `OryksaPhoneVoice` | `tv`, `pollWaitSec`, `retryPauseMs` | `state`, `active`, `pairing`, `text`, `lastText`, `lastError` | `start`, `stopPairing`, `restart` |
| `OryksaPairingCard` | `tv`, `phoneVoice`, `autoStart`, `unit`, colores | `cardWidth`, `cardHeight` | |

Los tamaños son para un canal de 1920x1080 (`ui_resolutions=fhd`). Para 1280x720 ajusta `screenWidth` y `screenHeight` (y `unit` en la tarjeta).

## Canal de demostración

`demo/` es un canal de prueba con los botones Escuchar a la presentadora, Abrir el asistente, Hablar por el móvil, Cambiar el idioma y Solo subtítulos.

```bash
npm install
npm run package            # dist/oryksa-tv-roku-demo-1.0.0.zip: la demostración SIMULADA
ORYKSA_CHAT_TOKEN=oryk_pub_... npm run package   # también dist/oryksa-tv-roku-demo-REAL-1.0.0.zip: el servidor real
```

Instala el zip en un Roku en modo desarrollador. La demostración SIMULADA nunca llama a ORYKSA y no prueba nada sobre tu cuenta; en ella, `*` hace que el móvil simulado se conecte y hable. El zip REAL lleva un token del chat: nunca lo subas a git ni lo compartas. La demostración escribe en la consola de depuración (`telnet <ip-del-roku> 8085`) una línea por cada frase de la presentadora, con lo que respondió el servidor (nunca el token).

## Pruebas (fuera del aparato)

```bash
npm test            # la lógica pura en un intérprete BrightScript de la comunidad (herramienta de desarrollo, nunca va en el canal)
npm run validate    # todos los .brs y .xml por el compilador BrighterScript
npm run sim         # la demostración en un simulador SceneGraph de la comunidad, con teclas ECP y PNG en build/sim/
```

Ninguno de ellos es un Roku. Ver [NAO-PROVADO.md](NAO-PROVADO.md).

## Sobre el autor

**Weslley Harakawa** - Fundador de ORYKSA AI. En Lisboa, Portugal. Especialidades: inteligencia artificial, desarrollo web y móvil, tokenización en blockchain. Formación: University of the People.

- LinkedIn: https://www.linkedin.com/in/weslleyharakawa/
- ORYKSA AI Employees: https://oryksa.com (X: https://x.com/oryksa, Instagram: https://www.instagram.com/oryksaai, YouTube: https://www.youtube.com/@ORYKSA)

---

MIT License · ORYKSA AI Employees · W8 Atlantic Unipessoal Lda
