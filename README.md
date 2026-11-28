<p align="center"><img src="https://app.oryksa.com/static/oryksa_logo.png" width="300" alt="ORYKSA"></p>

# ORYKSA TV SDK for Roku

[![English](https://img.shields.io/badge/English-0891b2?style=for-the-badge)](README.md) [![Português](https://img.shields.io/badge/Portugu%C3%AAs-30363d?style=for-the-badge)](README.pt.md) [![Español](https://img.shields.io/badge/Espa%C3%B1ol-30363d?style=for-the-badge)](README.es.md) [![Français](https://img.shields.io/badge/Fran%C3%A7ais-30363d?style=for-the-badge)](README.fr.md)

Official Roku SDK of **ORYKSA AI Employees**: the AI that any Roku channel can add, driven only by the remote (arrows, OK, Back), with big letters and a focus you can see from the sofa. Native SceneGraph components written in BrightScript, no web view. The texts, voices, rules and buttons come from your ORYKSA account; the SDK only draws generic pieces. It behaves like the ORYKSA TV SDKs for Flutter and Android.

* Docs: https://developer.oryksa.com
* API: `https://api.oryksa.com/v1`

> **Status of 1.0.0.** The pure logic is tested off the device (`npm test`), every `.brs` and `.xml` passes the BrighterScript compiler, and the demo channel runs end to end in a community SceneGraph simulator. **It has not been run on a real Roku yet.** What is still to prove, and how, is in [NAO-PROVADO.md](NAO-PROVADO.md) (Portuguese).

## What it has

* **Presenter** (`OryksaPresenter`): the AI speaks on screen with the voice of the viewer's language, chosen by the server, and big subtitles. Lines she already said are kept on the device, so the server does not have to make the same voice again.
* **Assistant panel** (`OryksaAssistant`): a conversation with the AI for the remote. The questions, buttons, rules and every text come from the server in the chosen language. Typing uses the Roku keyboard.
* **Phone voice** (`OryksaPhoneVoice` and `OryksaPairingCard`): the TV shows a QR code and a short code, the phone opens the ORYKSA page, and what the person says arrives in your channel as text.
* **`ai`** on `OryksaTv`: your own AI tasks (instructions and input in, text or JSON out), for example to moderate or classify.

## Install

**Copy the components** (simplest): copy `lib/components/` into your channel's `components/` folder, keeping the paths (`components/Oryksa*.xml`, `components/Oryksa*.brs` and `components/oryksa/*.brs`).

**Or load the component library**: `npm run package` makes `dist/oryksa-tv-roku-lib-1.0.0.zip` (manifest `sg_component_libs_provided=OryksaTV`). Host it on HTTPS and load it with a `ComponentLibrary` node before you create the pieces:

```xml
<ComponentLibrary id="OryksaTV" uri="https://cdn.example.com/oryksa-tv-roku-lib-1.0.0.zip" />
```

Wait for its `loadStatus` to be `ready`. Loading it as a library is not proven on a real Roku yet (see NAO-PROVADO.md).

## Quick start

```brightscript
' In the init() of your Scene (render thread).
m.tv = CreateObject("roSGNode", "OryksaTv")
m.tv.chatToken = "oryk_pub_..."   ' your business's PUBLIC chat token, or m.tv.clientToken from your server
m.tv.locale = "pt-BR"             ' the language of your screen; by default the device's

' 1. The presenter: put her over your screen (last child, so she is drawn on top).
m.presenter = CreateObject("roSGNode", "OryksaPresenter")
m.presenter.tv = m.tv
m.top.appendChild(m.presenter)
m.presenter.callFunc("say", {text: "Welcome! I am your host tonight."})
m.presenter.callFunc("say", {text: "Tonight's theme: travel.", voice: false})   ' subtitles only, no sound
m.presenter.callFunc("sayGenerated", {instructions: "Announce the next round in one short sentence.", input: "Round 2"})
m.presenter.observeField("started", "onHostStarts")   ' lower your music or video
m.presenter.observeField("ended", "onHostEnds")

' 2. The assistant panel (Back closes it).
m.panel = CreateObject("roSGNode", "OryksaAssistant")
m.panel.tv = m.tv
m.panel.presenter = m.presenter          ' she reads the replies when the server allows it
m.panel.observeField("closed", "onPanelClosed")   ' remove it and give the focus back
m.top.appendChild(m.panel)
m.panel.setFocus(true)

' 3. The phone as the microphone.
m.phone = CreateObject("roSGNode", "OryksaPhoneVoice")
m.phone.tv = m.tv
m.phone.observeField("text", "onViewerSaid")        ' each text the person said
m.card = CreateObject("roSGNode", "OryksaPairingCard")
m.card.phoneVoice = m.phone                          ' it starts the pairing and shows the QR
m.top.appendChild(m.card)

' 4. Your own AI task: the answer arrives in m.tv.aiResult ({id, ok, text, json, error}).
m.tv.observeField("aiResult", "onAiResult")
m.tv.callFunc("ai", {instructions: "Is this nickname appropriate? Answer yes or no.", input: "nick123"})
```

## Interactions

* Each presenter line is charged by the ORYKSA interaction cost table every time she says it or shows it (per piece of up to 600 characters), a repeated line and a subtitles-only line too: a spoken line at the voice price, a subtitles-only line at the text price. The exact number comes in the `X-ORYKSA-Interactions-Spent` header, and a line the server did not count is not shown.
* For this the SDK calls `POST /v1/client/tts` for EVERY line, also one the device already has (then it sends `"cached": true` and the `"voice_rev"`, so the server charges it without making the voice again) and a subtitles-only one (`"voice": false`).
* The line is shown or played only when `X-ORYKSA-Interactions-Spent` is 1 or more. When the header is missing or 0, nothing is shown, the presenter's `error` field gets the code `not_counted`, and she stops at that piece. `402 interactions_exhausted` stops her too.
* Each text heard on the phone, each chat reply and each `ai` answer are charged too, by the ORYKSA interaction cost table.
* The `speech` field of the presenter tells what the server answered for each line (`interactionsSpent`, `voiceStatus`, `voiceRev`, `bytes`), for your logs.

## Session (no secret key in a channel)

* **Without a server of your own**: set `chatToken` to your business's public chat token (ORYKSA > Connectors > Website chat). The SDK opens a public session (`POST /v1/public/sessions` with `platform` `roku` and `app_id`, by default the channel id). When your business limits its chat, it must allow your channel. `app_id` is a filter, not strong protection (it can be imitated).
* **With your server** (the strong protection): your server calls `POST /v1/sessions` with the secret key and gives the session token `oryk_cs_...` to the channel: set `clientToken`. When it expires, the SDK sets `tokenNeeded` to true and waits `tokenWaitMs` for a new `clientToken`.
* Keep `conversationId` on the device (registry) to keep the conversation between launches.

## Languages and texts

The ORYKSA server picks the voice and the texts for the locale (`GET /v1/client/agent?locale=`, block `tv`). There are native voices for pt-BR, pt-PT, es-ES, es-419, fr-FR, de-DE, en-US and en-GB, and any other language uses the US English voice. Changing `m.tv.locale` reads the texts again. When the server cannot be reached the pieces keep working with short English texts.

## The remote

* While she speaks, the presenter holds the focus: OK and Back stop her, and the focus goes back where it was. With `remoteSkips` false she never takes the focus: call `m.presenter.callFunc("handleKey", {key: key, press: press})` from your `onKeyEvent` instead.
* In the panel, left and right move along the buttons, up and down go to the messages (and scroll them), OK presses, Back closes.
* The panel's "Type a message" button opens the Roku keyboard. Only its Send button sends; Back closes it without sending.
* On Roku the phone is the microphone: this SDK does not use a microphone on the TV.

## Main fields

| Node | In | Out | Functions |
|---|---|---|---|
| `OryksaTv` | `chatToken`, `clientToken`, `locale`, `appId`, `conversationId`, `customerName`, `baseUrl`, `timeoutMs`, `cacheRoot`, `simulated` | `config`, `configError`, `aiResult`, `tokenNeeded` | `loadConfig`, `markConfigStale`, `ai`, `getText` |
| `OryksaPresenter` | `tv`, `remoteSkips`, `showWhenIdle`, `screenWidth`, `screenHeight`, colours | `phase`, `busy`, `line`, `text`, `started`, `ended`, `error`, `speech`, `generated` | `say`, `sayGenerated`, `stopSpeaking`, `handleKey` |
| `OryksaAssistant` | `tv`, `presenter`, `phoneVoice`, `appContext`, `sidePanel`, `screenWidth`, `screenHeight`, colours | `closed` | `closePanel`, `sendMessage` |
| `OryksaPhoneVoice` | `tv`, `pollWaitSec`, `retryPauseMs` | `state`, `active`, `pairing`, `text`, `lastText`, `lastError` | `start`, `stopPairing`, `restart` |
| `OryksaPairingCard` | `tv`, `phoneVoice`, `autoStart`, `unit`, colours | `cardWidth`, `cardHeight` | |

Sizes are for a 1920x1080 channel (`ui_resolutions=fhd`). For 1280x720 set `screenWidth` and `screenHeight` (and `unit` on the card) to match.

## Demo channel

`demo/` is a test channel with the buttons Hear the host, Open the assistant, Talk on your phone, Change the language and Subtitles only.

```bash
npm install
npm run package            # dist/oryksa-tv-roku-demo-1.0.0.zip: the SIMULATED demo
ORYKSA_CHAT_TOKEN=oryk_pub_... npm run package   # also dist/oryksa-tv-roku-demo-REAL-1.0.0.zip: the real server
```

Sideload the zip on a Roku in developer mode. The SIMULATED demo never calls ORYKSA and proves nothing about your account; in it, `*` makes the simulated phone connect and speak. The REAL zip holds a chat token: never commit or share it. The demo writes to the debug console (`telnet <roku-ip> 8085`) one line per presenter line, with what the server answered (never the token).

## Tests (off the device)

```bash
npm test            # the pure logic in a community BrightScript interpreter (dev tool, never shipped)
npm run validate    # every .brs and .xml through the BrighterScript compiler
npm run sim         # the demo in a community SceneGraph simulator, driven by ECP keys, with PNGs in build/sim/
```

None of these is a Roku. See [NAO-PROVADO.md](NAO-PROVADO.md).

## About the author

**Weslley Harakawa** - Founder of ORYKSA AI. Based in Lisbon, Portugal. Specialties: artificial intelligence, web and mobile development, blockchain tokenization. Education: University of the People.

- LinkedIn: https://www.linkedin.com/in/weslleyharakawa/
- ORYKSA AI Employees: https://oryksa.com (X: https://x.com/oryksa, Instagram: https://www.instagram.com/oryksaai, YouTube: https://www.youtube.com/@ORYKSA)

---

MIT License · ORYKSA AI Employees · W8 Atlantic Unipessoal Lda
