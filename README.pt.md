<p align="center"><img src="https://app.oryksa.com/static/oryksa_logo.png" width="300" alt="ORYKSA"></p>

# SDK de TV da ORYKSA para Roku

[![English](https://img.shields.io/badge/English-30363d?style=for-the-badge)](README.md) [![Português](https://img.shields.io/badge/Portugu%C3%AAs-0891b2?style=for-the-badge)](README.pt.md) [![Español](https://img.shields.io/badge/Espa%C3%B1ol-30363d?style=for-the-badge)](README.es.md) [![Français](https://img.shields.io/badge/Fran%C3%A7ais-30363d?style=for-the-badge)](README.fr.md)

SDK oficial para Roku da **ORYKSA AI Employees**: a IA que qualquer canal Roku pode pôr, usada só com o comando (setas, OK, Voltar), com letra grande e um foco que se vê do sofá. Componentes SceneGraph nativos escritos em BrightScript, sem web view. Os textos, as vozes, as regras e os botões vêm da tua conta ORYKSA; o SDK só desenha peças genéricas. Comporta-se como os SDKs de TV da ORYKSA para Flutter e Android.

* Documentação: https://developer.oryksa.com/pt/sdks
* API: `https://api.oryksa.com/v1`

> **Estado da 1.0.0.** A lógica pura está testada fora do aparelho (`npm test`), todos os `.brs` e `.xml` passam no compilador BrighterScript, e o canal de demonstração corre do princípio ao fim num simulador SceneGraph da comunidade. **Ainda não correu num Roku real.** O que falta provar, e como, está em [NAO-PROVADO.md](NAO-PROVADO.md).

## O que tem

* **Apresentadora** (`OryksaPresenter`): a IA fala no ecrã com a voz da língua de quem vê, escolhida pelo servidor, e legendas grandes. As falas que ela já disse ficam guardadas no aparelho, para o servidor não ter de fazer a mesma voz outra vez.
* **Painel de assistente** (`OryksaAssistant`): uma conversa com a IA para o comando. As perguntas, os botões, as regras e todos os textos vêm do servidor na língua escolhida. Para escrever usa o teclado do Roku.
* **Voz pelo telemóvel** (`OryksaPhoneVoice` e `OryksaPairingCard`): a TV mostra um código QR e um código curto, o telemóvel abre a página da ORYKSA e o que a pessoa diz chega ao teu canal como texto.
* **`ai`** no `OryksaTv`: as tuas próprias tarefas de IA (instruções e entrada; sai texto ou JSON), por exemplo para moderar ou classificar.

## Instalar

**Copiar os componentes** (o mais simples): copia `lib/components/` para a pasta `components/` do teu canal, com os mesmos caminhos (`components/Oryksa*.xml`, `components/Oryksa*.brs` e `components/oryksa/*.brs`).

**Ou carregar a biblioteca de componentes**: `npm run package` faz `dist/oryksa-tv-roku-lib-1.0.0.zip` (manifest `sg_component_libs_provided=OryksaTV`). Aloja-o em HTTPS e carrega-o com um nó `ComponentLibrary` antes de criares as peças:

```xml
<ComponentLibrary id="OryksaTV" uri="https://cdn.example.com/oryksa-tv-roku-lib-1.0.0.zip" />
```

Espera que o `loadStatus` seja `ready`. Carregar como biblioteca ainda não está provado num Roku real (ver NAO-PROVADO.md).

## Começar

```brightscript
' No init() da tua Scene (render thread).
m.tv = CreateObject("roSGNode", "OryksaTv")
m.tv.chatToken = "oryk_pub_..."   ' o token PÚBLICO do chat do teu negócio, ou m.tv.clientToken do teu servidor
m.tv.locale = "pt-PT"             ' a língua do teu ecrã; por omissão a do aparelho

' 1. A apresentadora: põe-na por cima do teu ecrã (último filho, para ficar à frente).
m.presenter = CreateObject("roSGNode", "OryksaPresenter")
m.presenter.tv = m.tv
m.top.appendChild(m.presenter)
m.presenter.callFunc("say", {text: "Bem-vindos! Sou a vossa apresentadora."})
m.presenter.callFunc("say", {text: "O tema de hoje: viagens.", voice: false})   ' só legendas, sem som
m.presenter.callFunc("sayGenerated", {instructions: "Anuncia a próxima ronda numa frase curta.", input: "Ronda 2"})
m.presenter.observeField("started", "onHostStarts")   ' baixa a tua música ou o teu vídeo
m.presenter.observeField("ended", "onHostEnds")

' 2. O painel de assistente (Voltar fecha-o).
m.panel = CreateObject("roSGNode", "OryksaAssistant")
m.panel.tv = m.tv
m.panel.presenter = m.presenter          ' ela lê as respostas quando o servidor deixa
m.panel.observeField("closed", "onPanelClosed")   ' tira-o e devolve o foco
m.top.appendChild(m.panel)
m.panel.setFocus(true)

' 3. O telemóvel como microfone.
m.phone = CreateObject("roSGNode", "OryksaPhoneVoice")
m.phone.tv = m.tv
m.phone.observeField("text", "onViewerSaid")        ' cada texto que a pessoa disse
m.card = CreateObject("roSGNode", "OryksaPairingCard")
m.card.phoneVoice = m.phone                          ' começa o emparelhamento e mostra o QR
m.top.appendChild(m.card)

' 4. Uma tarefa de IA tua: a resposta chega a m.tv.aiResult ({id, ok, text, json, error}).
m.tv.observeField("aiResult", "onAiResult")
m.tv.callFunc("ai", {instructions: "Esta alcunha é adequada? Responde sim ou não.", input: "nick123"})
```

## Interações

* Cada fala da apresentadora é cobrada pela tabela de custos de interação da ORYKSA sempre que ela a diz ou a mostra (por cada pedaço de até 600 caracteres), também a fala repetida e a fala só com legendas: a fala com voz ao preço de voz e a fala só com legendas ao preço de texto. O número exato vem no cabeçalho `X-ORYKSA-Interactions-Spent`, e uma fala que o servidor não contou não aparece.
* Para isso o SDK chama `POST /v1/client/tts` em TODAS as falas, também na que o aparelho já tem (manda então `"cached": true` e o `"voice_rev"`, e o servidor cobra-a sem fazer a voz outra vez) e na só com legendas (`"voice": false`).
* A fala só aparece ou toca quando `X-ORYKSA-Interactions-Spent` é 1 ou mais. Sem o cabeçalho, ou com 0, nada aparece, o campo `error` da apresentadora recebe o código `not_counted` e ela para nesse pedaço. `402 interactions_exhausted` também a para.
* Cada texto ouvido no telemóvel, cada resposta do chat e cada resposta do `ai` também são cobrados pela tabela de custos de interação.
* O campo `speech` da apresentadora diz o que o servidor respondeu a cada fala (`interactionsSpent`, `voiceStatus`, `voiceRev`, `bytes`), para os teus registos.

## Sessão (nunca a chave secreta num canal)

* **Sem servidor próprio**: põe em `chatToken` o token público do chat do teu negócio (ORYKSA > Conectores > Chat do site). O SDK abre uma sessão pública (`POST /v1/public/sessions` com `platform` `roku` e `app_id`, por omissão o id do canal). Quando o negócio limita o chat, tem de autorizar o teu canal. O `app_id` filtra mas não é proteção forte (pode ser imitado).
* **Com o teu servidor** (a proteção forte): o teu servidor chama `POST /v1/sessions` com a chave secreta e dá ao canal o token de sessão `oryk_cs_...`: põe-no em `clientToken`. Quando expira, o SDK põe `tokenNeeded` a true e espera `tokenWaitMs` por um `clientToken` novo.
* Guarda o `conversationId` no aparelho (registry) para manter a conversa entre arranques.

## Línguas e textos

O servidor da ORYKSA escolhe a voz e os textos para o locale (`GET /v1/client/agent?locale=`, bloco `tv`). Há vozes nativas para pt-BR, pt-PT, es-ES, es-419, fr-FR, de-DE, en-US e en-GB, e as outras línguas usam a voz de inglês dos EUA. Mudar `m.tv.locale` volta a ler os textos. Quando o servidor não responde, as peças continuam a funcionar com textos curtos em inglês.

## O comando

* Enquanto fala, a apresentadora fica com o foco: OK e Voltar param-na e o foco volta para onde estava. Com `remoteSkips` a false ela nunca fica com o foco: chama então `m.presenter.callFunc("handleKey", {key: key, press: press})` no teu `onKeyEvent`.
* No painel, esquerda e direita andam pelos botões, cima e baixo vão às mensagens (e deslizam-nas), OK carrega, Voltar fecha.
* O botão "Escrever uma mensagem" do painel abre o teclado do Roku. Só o botão Enviar envia; Voltar fecha-o sem enviar.
* No Roku o microfone é o telemóvel: este SDK não usa um microfone da TV.

## Campos principais

| Nó | Entrada | Saída | Funções |
|---|---|---|---|
| `OryksaTv` | `chatToken`, `clientToken`, `locale`, `appId`, `conversationId`, `customerName`, `baseUrl`, `timeoutMs`, `cacheRoot`, `simulated` | `config`, `configError`, `aiResult`, `tokenNeeded` | `loadConfig`, `markConfigStale`, `ai`, `getText` |
| `OryksaPresenter` | `tv`, `remoteSkips`, `showWhenIdle`, `screenWidth`, `screenHeight`, cores | `phase`, `busy`, `line`, `text`, `started`, `ended`, `error`, `speech`, `generated` | `say`, `sayGenerated`, `stopSpeaking`, `handleKey` |
| `OryksaAssistant` | `tv`, `presenter`, `phoneVoice`, `appContext`, `sidePanel`, `screenWidth`, `screenHeight`, cores | `closed` | `closePanel`, `sendMessage` |
| `OryksaPhoneVoice` | `tv`, `pollWaitSec`, `retryPauseMs` | `state`, `active`, `pairing`, `text`, `lastText`, `lastError` | `start`, `stopPairing`, `restart` |
| `OryksaPairingCard` | `tv`, `phoneVoice`, `autoStart`, `unit`, cores | `cardWidth`, `cardHeight` | |

Os tamanhos são para um canal de 1920x1080 (`ui_resolutions=fhd`). Para 1280x720 põe `screenWidth` e `screenHeight` (e `unit` no cartão) a condizer.

## Canal de demonstração

`demo/` é um canal de teste com os botões Ouvir a apresentadora, Abrir o assistente, Falar pelo telemóvel, Mudar a língua e Só legendas.

```bash
npm install
npm run package            # dist/oryksa-tv-roku-demo-1.0.0.zip: a demonstração SIMULADA
ORYKSA_CHAT_TOKEN=oryk_pub_... npm run package   # também dist/oryksa-tv-roku-demo-REAL-1.0.0.zip: o servidor real
```

Instala o zip num Roku em modo de programador. A demonstração SIMULADA nunca chama a ORYKSA e não prova nada sobre a tua conta; nela, `*` faz o telemóvel simulado ligar-se e falar. O zip REAL leva um token do chat: nunca o ponhas no git nem o partilhes. A demonstração escreve na consola de depuração (`telnet <ip-do-roku> 8085`) uma linha por cada fala da apresentadora, com o que o servidor respondeu (nunca o token).

## Testes (fora do aparelho)

```bash
npm test            # a lógica pura num interpretador BrightScript da comunidade (ferramenta de desenvolvimento, nunca vai no canal)
npm run validate    # todos os .brs e .xml pelo compilador BrighterScript
npm run sim         # a demonstração num simulador SceneGraph da comunidade, com teclas ECP e PNGs em build/sim/
```

Nenhum destes é um Roku. Ver [NAO-PROVADO.md](NAO-PROVADO.md).

## Sobre o autor

**Weslley Harakawa** - Fundador da ORYKSA AI. Em Lisboa, Portugal. Especialidades: inteligência artificial, desenvolvimento web e mobile, tokenização em blockchain. Formação: University of the People.

- LinkedIn: https://www.linkedin.com/in/weslleyharakawa/
- ORYKSA AI Employees: https://oryksa.com (X: https://x.com/oryksa, Instagram: https://www.instagram.com/oryksaai, YouTube: https://www.youtube.com/@ORYKSA)

---

MIT License · ORYKSA AI Employees · W8 Atlantic Unipessoal Lda
