<p align="center"><img src="https://app.oryksa.com/static/oryksa_logo.png" width="300" alt="ORYKSA"></p>

# SDK TV ORYKSA pour Roku

[![English](https://img.shields.io/badge/English-30363d?style=for-the-badge)](README.md) [![Português](https://img.shields.io/badge/Portugu%C3%AAs-30363d?style=for-the-badge)](README.pt.md) [![Español](https://img.shields.io/badge/Espa%C3%B1ol-30363d?style=for-the-badge)](README.es.md) [![Français](https://img.shields.io/badge/Fran%C3%A7ais-0891b2?style=for-the-badge)](README.fr.md)

SDK officiel pour Roku d'**ORYKSA AI Employees** : l'IA que n'importe quelle chaîne Roku peut ajouter, pilotée uniquement à la télécommande (flèches, OK, Retour), avec de grandes lettres et un focus visible depuis le canapé. Des composants SceneGraph natifs écrits en BrightScript, sans web view. Les textes, les voix, les règles et les boutons viennent de votre compte ORYKSA ; le SDK ne dessine que des pièces génériques. Il se comporte comme les SDK TV d'ORYKSA pour Flutter et Android.

* Documentation : https://developer.oryksa.com/fr/sdks
* API : `https://api.oryksa.com/v1`

> **État de la 1.0.0.** La logique pure est testée hors de l'appareil (`npm test`), tous les `.brs` et `.xml` passent le compilateur BrighterScript, et la chaîne de démonstration fonctionne de bout en bout dans un simulateur SceneGraph de la communauté. **Elle n'a pas encore tourné sur un vrai Roku.** Ce qu'il reste à prouver, et comment, se trouve dans [NAO-PROVADO.md](NAO-PROVADO.md) (en portugais).

## Ce qu'il contient

* **Présentatrice** (`OryksaPresenter`) : l'IA parle à l'écran avec la voix de la langue du spectateur, choisie par le serveur, et de grands sous-titres. Les phrases qu'elle a déjà dites sont gardées sur l'appareil, pour que le serveur n'ait pas à refaire la même voix.
* **Panneau d'assistant** (`OryksaAssistant`) : une conversation avec l'IA pour la télécommande. Les questions, les boutons, les règles et tous les textes viennent du serveur dans la langue choisie. Pour écrire, il utilise le clavier du Roku.
* **Voix par le téléphone** (`OryksaPhoneVoice` et `OryksaPairingCard`) : la TV affiche un QR code et un code court, le téléphone ouvre la page ORYKSA, et ce que la personne dit arrive dans votre chaîne sous forme de texte.
* **`ai`** sur `OryksaTv` : vos propres tâches d'IA (instructions et entrée ; en sortie du texte ou du JSON), par exemple pour modérer ou classer.

## Installer

**Copier les composants** (le plus simple) : copiez `lib/components/` dans le dossier `components/` de votre chaîne, avec les mêmes chemins (`components/Oryksa*.xml`, `components/Oryksa*.brs` et `components/oryksa/*.brs`).

**Ou charger la bibliothèque de composants** : `npm run package` produit `dist/oryksa-tv-roku-lib-1.0.0.zip` (manifest `sg_component_libs_provided=OryksaTV`). Hébergez-le en HTTPS et chargez-le avec un nœud `ComponentLibrary` avant de créer les pièces :

```xml
<ComponentLibrary id="OryksaTV" uri="https://cdn.example.com/oryksa-tv-roku-lib-1.0.0.zip" />
```

Attendez que son `loadStatus` soit `ready`. Le chargement en bibliothèque n'est pas encore prouvé sur un vrai Roku (voir NAO-PROVADO.md).

## Démarrer

```brightscript
' Dans le init() de votre Scene (render thread).
m.tv = CreateObject("roSGNode", "OryksaTv")
m.tv.chatToken = "oryk_pub_..."   ' le token PUBLIC du chat de votre entreprise, ou m.tv.clientToken de votre serveur
m.tv.locale = "fr-FR"             ' la langue de votre écran ; par défaut celle de l'appareil

' 1. La présentatrice : placez-la au-dessus de votre écran (dernier enfant, pour qu'elle soit devant).
m.presenter = CreateObject("roSGNode", "OryksaPresenter")
m.presenter.tv = m.tv
m.top.appendChild(m.presenter)
m.presenter.callFunc("say", {text: "Bienvenue ! Je suis votre présentatrice."})
m.presenter.callFunc("say", {text: "Le thème de ce soir : les voyages.", voice: false})   ' sous-titres seuls, sans son
m.presenter.callFunc("sayGenerated", {instructions: "Annonce la manche suivante en une phrase courte.", input: "Manche 2"})
m.presenter.observeField("started", "onHostStarts")   ' baissez votre musique ou votre vidéo
m.presenter.observeField("ended", "onHostEnds")

' 2. Le panneau d'assistant (Retour le ferme).
m.panel = CreateObject("roSGNode", "OryksaAssistant")
m.panel.tv = m.tv
m.panel.presenter = m.presenter          ' elle lit les réponses quand le serveur le permet
m.panel.observeField("closed", "onPanelClosed")   ' retirez-le et rendez le focus
m.top.appendChild(m.panel)
m.panel.setFocus(true)

' 3. Le téléphone comme micro.
m.phone = CreateObject("roSGNode", "OryksaPhoneVoice")
m.phone.tv = m.tv
m.phone.observeField("text", "onViewerSaid")        ' chaque texte que la personne a dit
m.card = CreateObject("roSGNode", "OryksaPairingCard")
m.card.phoneVoice = m.phone                          ' il lance l'appairage et affiche le QR code
m.top.appendChild(m.card)

' 4. Une tâche d'IA à vous : la réponse arrive dans m.tv.aiResult ({id, ok, text, json, error}).
m.tv.observeField("aiResult", "onAiResult")
m.tv.callFunc("ai", {instructions: "Ce pseudo est-il approprié ? Réponds oui ou non.", input: "nick123"})
```

## Interactions

* Chaque phrase de la présentatrice est facturée selon la grille des coûts d'interaction ORYKSA chaque fois qu'elle la dit ou l'affiche (par morceau de 600 caractères au plus), la phrase répétée et la phrase en sous-titres seuls aussi : la phrase avec voix au prix de la voix, la phrase en sous-titres seuls au prix du texte. Le nombre exact arrive dans l'en-tête `X-ORYKSA-Interactions-Spent`, et une phrase que le serveur n'a pas comptée n'apparaît pas.
* Pour cela le SDK appelle `POST /v1/client/tts` pour CHAQUE phrase, aussi celle que l'appareil a déjà (il envoie alors `"cached": true` et le `"voice_rev"`, et le serveur la facture sans refaire la voix) et celle en sous-titres seuls (`"voice": false`).
* La phrase n'apparaît ou ne se joue que lorsque `X-ORYKSA-Interactions-Spent` vaut 1 ou plus. Sans l'en-tête, ou à 0, rien n'apparaît, le champ `error` de la présentatrice reçoit le code `not_counted` et elle s'arrête à ce morceau. `402 interactions_exhausted` l'arrête aussi.
* Chaque texte entendu sur le téléphone, chaque réponse du chat et chaque réponse de `ai` sont aussi facturés selon la grille des coûts d'interaction.
* Le champ `speech` de la présentatrice indique ce que le serveur a répondu pour chaque phrase (`interactionsSpent`, `voiceStatus`, `voiceRev`, `bytes`), pour vos journaux.

## Session (jamais la clé secrète dans une chaîne)

* **Sans serveur à vous** : mettez dans `chatToken` le token public du chat de votre entreprise (ORYKSA > Connecteurs > Chat du site). Le SDK ouvre une session publique (`POST /v1/public/sessions` avec `platform` `roku` et `app_id`, par défaut l'id de la chaîne). Quand l'entreprise limite son chat, elle doit autoriser votre chaîne. `app_id` filtre mais n'est pas une protection forte (il peut être imité).
* **Avec votre serveur** (la protection forte) : votre serveur appelle `POST /v1/sessions` avec la clé secrète et donne à la chaîne le token de session `oryk_cs_...` : mettez-le dans `clientToken`. Quand il expire, le SDK met `tokenNeeded` à true et attend `tokenWaitMs` un nouveau `clientToken`.
* Gardez le `conversationId` sur l'appareil (registry) pour garder la conversation d'un lancement à l'autre.

## Langues et textes

Le serveur ORYKSA choisit la voix et les textes pour la locale (`GET /v1/client/agent?locale=`, bloc `tv`). Il y a des voix natives pour pt-BR, pt-PT, es-ES, es-419, fr-FR, de-DE, en-US et en-GB, et les autres langues utilisent la voix anglaise des États-Unis. Changer `m.tv.locale` relit les textes. Quand le serveur ne répond pas, les pièces continuent de fonctionner avec de courts textes en anglais.

## La télécommande

* Pendant qu'elle parle, la présentatrice garde le focus : OK et Retour l'arrêtent, et le focus revient là où il était. Avec `remoteSkips` à false, elle ne prend jamais le focus : appelez alors `m.presenter.callFunc("handleKey", {key: key, press: press})` depuis votre `onKeyEvent`.
* Dans le panneau, gauche et droite parcourent les boutons, haut et bas vont aux messages (et les font défiler), OK appuie, Retour ferme.
* Le bouton « Écrire un message » du panneau ouvre le clavier du Roku. Seul son bouton Envoyer envoie ; Retour le ferme sans envoyer.
* Sur Roku, le micro est le téléphone : ce SDK n'utilise pas de micro de la TV.

## Champs principaux

| Nœud | Entrée | Sortie | Fonctions |
|---|---|---|---|
| `OryksaTv` | `chatToken`, `clientToken`, `locale`, `appId`, `conversationId`, `customerName`, `baseUrl`, `timeoutMs`, `cacheRoot`, `simulated` | `config`, `configError`, `aiResult`, `tokenNeeded` | `loadConfig`, `markConfigStale`, `ai`, `getText` |
| `OryksaPresenter` | `tv`, `remoteSkips`, `showWhenIdle`, `screenWidth`, `screenHeight`, couleurs | `phase`, `busy`, `line`, `text`, `started`, `ended`, `error`, `speech`, `generated` | `say`, `sayGenerated`, `stopSpeaking`, `handleKey` |
| `OryksaAssistant` | `tv`, `presenter`, `phoneVoice`, `appContext`, `sidePanel`, `screenWidth`, `screenHeight`, couleurs | `closed` | `closePanel`, `sendMessage` |
| `OryksaPhoneVoice` | `tv`, `pollWaitSec`, `retryPauseMs` | `state`, `active`, `pairing`, `text`, `lastText`, `lastError` | `start`, `stopPairing`, `restart` |
| `OryksaPairingCard` | `tv`, `phoneVoice`, `autoStart`, `unit`, couleurs | `cardWidth`, `cardHeight` | |

Les tailles sont pour une chaîne en 1920x1080 (`ui_resolutions=fhd`). En 1280x720, réglez `screenWidth` et `screenHeight` (et `unit` sur la carte) en conséquence.

## Chaîne de démonstration

`demo/` est une chaîne de test avec les boutons Écouter la présentatrice, Ouvrir l'assistant, Parler avec le téléphone, Changer de langue et Sous-titres seuls.

```bash
npm install
npm run package            # dist/oryksa-tv-roku-demo-1.0.0.zip : la démo SIMULÉE
ORYKSA_CHAT_TOKEN=oryk_pub_... npm run package   # aussi dist/oryksa-tv-roku-demo-REAL-1.0.0.zip : le vrai serveur
```

Installez le zip sur un Roku en mode développeur. La démo SIMULÉE n'appelle jamais ORYKSA et ne prouve rien sur votre compte ; dans celle-ci, `*` fait se connecter et parler le téléphone simulé. Le zip REAL contient un token de chat : ne le mettez jamais dans git et ne le partagez pas. La démo écrit dans la console de débogage (`telnet <ip-du-roku> 8085`) une ligne par phrase de la présentatrice, avec la réponse du serveur (jamais le token).

## Tests (hors de l'appareil)

```bash
npm test            # la logique pure dans un interpréteur BrightScript de la communauté (outil de développement, jamais dans la chaîne)
npm run validate    # tous les .brs et .xml par le compilateur BrighterScript
npm run sim         # la démo dans un simulateur SceneGraph de la communauté, avec des touches ECP et des PNG dans build/sim/
```

Aucun d'eux n'est un Roku. Voir [NAO-PROVADO.md](NAO-PROVADO.md).

## À propos de l'auteur

**Weslley Harakawa** - Fondateur d'ORYKSA AI. À Lisbonne, Portugal. Spécialités : intelligence artificielle, développement web et mobile, tokenisation blockchain. Formation : University of the People.

- LinkedIn: https://www.linkedin.com/in/weslleyharakawa/
- ORYKSA AI Employees: https://oryksa.com (X: https://x.com/oryksa, Instagram: https://www.instagram.com/oryksaai, YouTube: https://www.youtube.com/@ORYKSA)

---

MIT License · ORYKSA AI Employees · W8 Atlantic Unipessoal Lda
