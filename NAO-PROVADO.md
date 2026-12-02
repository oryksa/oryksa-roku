# O que NÃO está provado num Roku real (SDK de TV da ORYKSA para Roku 1.0.0)

**Nada deste SDK correu num Roku real.** Não houve Roku nem o Roku Cloud Emulator (é pago, só nos EUA e para contas inscritas). Este ficheiro diz o que foi feito fora do aparelho, o que falta provar e como se prova cada ponto num Roku em modo de programador.

## O que correu (fora do Roku)

| O quê | Como | O que prova | O que NÃO prova |
|---|---|---|---|
| Testes da lógica pura | `npm test`: o interpretador BrightScript da comunidade `brs-node` (ferramenta de desenvolvimento) | pedidos (`/client/tts` com `voice:false`, `cached`+`voice_rev`), leitura dos cabeçalhos em qualquer caixa, a regra da cobrança (Spent >= 1 aparece; sem cabeçalho, 0 ou texto: não aparece e erro `not_counted`; 402 para nos pedaços seguintes), pedaços de 600 caracteres, chave da cache, locales, configuração, emparelhamento e eventos, servidor simulado, textos da demonstração | que o Roku se comporte igual ao interpretador |
| Validação | `npm run validate`: o compilador BrighterScript (`bsc`) sobre todos os `.brs` e `.xml` da biblioteca e da demonstração | sintaxe, XML dos componentes, caminhos dos scripts, funções que não existem | o comportamento em execução |
| Simulador SceneGraph | `npm run sim`: o canal de demonstração SIMULADO no `brs-node` com SceneGraph, teclas por ECP em 127.0.0.1:8060 e PNG em `build/sim/` | o fluxo completo com Task nodes, observadores, foco, teclado, cartão do QR, painel, troca de língua; com o servidor simulado a responder `X-ORYKSA-Interactions-Spent: 0`, as falas não apareceram (`not_counted`) | nada do Roku: é um simulador da comunidade, sem rede real, sem áudio e com fontes próprias |
| Servidor REAL, fora do Roku (02/12/2026) | `npm run live` (só com `ORYKSA_LIVE=1` e `ORYKSA_TV_TOKEN_FILE` de uma conta de TESTE; gasta interações): o código da biblioteca (`OryksaTvHttp`, `OryksaTv_PresenterSay`, a porta da cobrança e o lado do Task `OryksaPresenterTask_Env`) no `brs-node`, contra `api.oryksa.com` | a sessão pública (`platform: roku`, `app_id: dev`); a configuração do servidor; `POST /client/tts` com `AsyncPostFromFileToFile` (MP3 de 36152 bytes em `tmp:/`), os cabeçalhos lidos no 200 e no 204; a cobrança (fala nova 3, a mesma com `cached`+`voice_rev` 3, só legendas 1, pela tabela de custos desse dia); a fala guardada com o nome SHA-1 | que o Roku faça o mesmo: é o interpretador da comunidade, não um Roku. Sem nó Audio (ela mostra as legendas, erro `no_audio`). O `brs-node` 2.6.2 enviava mal o ficheiro do corpo; `tools/live-xhr-fix.js` corrige-o só nessa corrida, sem mudar o código do SDK |

## O que falta provar num Roku real

1. **HTTPS para api.oryksa.com** com `roUrlTransfer` num Task, `SetCertificatesFile("common:/certs/ca-bundle.crt")` e `InitClientCertificates()`.
2. **Sessão pública**: `POST /v1/public/sessions` com `platform: "roku"` e `app_id` = `roAppInfo.GetID()` (num canal instalado à mão o id é `dev`); renovação do token no 401.
3. **A voz em ficheiro**: `AsyncPostFromFileToFile` para `POST /v1/client/tts` (resposta 200 com MP3 escrita em `tmp:/oryksa_tv_voice/dl_N.mp3`), a resposta 204 sem corpo, e o corpo JSON de um erro (402) no ficheiro. Se o Roku não escrever o corpo do erro, o código fica `http_402` em vez de `interactions_exhausted`; ela para na mesma.
4. **Cabeçalhos em 204 e 4xx**: `GetResponseHeadersArray()` com `X-ORYKSA-Interactions-Spent`, `X-ORYKSA-Voice-Status`, `X-ORYKSA-Voice-Rev` e `X-ORYKSA-Locale`.
5. **A cobrança com o servidor real**: cada fala (nova, repetida, só legendas) faz um pedido e só aparece com Spent >= 1. Fora do Roku já está provada (`npm run live`, 02/12/2026: 3, 3 e 1, pela tabela de custos desse dia); falta num Roku.
6. **Nó Audio a tocar o MP3 de `tmp:/`** (ContentNode `url` `tmp:/...mp3`, `streamFormat` `mp3`), os estados `playing` e `finished`, o campo `duration`, e as legendas a mudar ao ritmo da voz.
7. **As falas guardadas**: `MoveFile` para o nome SHA-1, a segunda vez com `cached: true`, e se `tmp:/` sobrevive a sair e voltar ao canal (se não sobreviver, testar `cacheRoot = "cachefs:/oryksa_tv_voice/"`).
8. **Long-poll de 25 s dentro do Task** (limite de 60 s), `AsyncCancel` ao parar, e o `DELETE /client/tv/pair/{id}` com `SetRequest("DELETE")` + `AsyncGetToString()`.
9. **QR**: o nó Poster com o `qr_png_url` em https; quando falha, o código no lugar do QR.
10. **Teclado**: `StandardKeyboardDialog` (ou `KeyboardDialog` em sistemas antigos), os botões Enviar e Fechar com os textos do servidor, Voltar fecha sem enviar e o foco volta aos botões.
11. **Foco e teclas**: enquanto ela fala, OK e Voltar param-na (Voltar nunca fecha o canal nessa altura) e o foco volta ao botão onde estava.
12. **Fontes**: `font:MediumSystemFont` / `font:MediumBoldSystemFont` com o `size` mudado; acentos (ã, ç, é, ñ, ü) e as reticências `…`.
13. **Biblioteca de componentes**: carregar `oryksa-tv-roku-lib-1.0.0.zip` alojado com um nó `ComponentLibrary`, os caminhos `pkg:/components/...` dentro da biblioteca, e o nome a usar ao criar os componentes (`OryksaPresenter` ou `OryksaTV:OryksaPresenter`).
14. **Ecrã HD** (1280x720) com `screenWidth`/`screenHeight` e desempenho num Roku antigo (o painel volta a desenhar as mensagens a cada resposta, no máximo 50).
15. **Funções de texto do sistema**: `ifString.EncodeUriComponent`, `Replace`, `Split`, `roRegex`, `roEVPDigest` (SHA-1) e `roDeviceInfo.GetRandomUUID()` na versão do Roku OS do aparelho.

## Como provar cada ponto num Roku em modo de programador

Preparação (uma vez):

1. No comando do Roku: Início 3 vezes, Cima 2 vezes, Direita, Esquerda, Direita, Esquerda, Direita. Ativar o instalador. A palavra-passe do modo de programador é do dono.
2. Fazer os zips: `npm run package` (demonstração SIMULADA) e, para o servidor real, `ORYKSA_CHAT_TOKEN=... npm run package` (gera `dist/oryksa-tv-roku-demo-REAL-1.0.0.zip`; o token de teste é dado pela MASTER e o zip nunca vai para o git). Anotar o sha256 impresso.
3. Instalar: abrir `http://<ip-do-roku>` (utilizador `rokudev`), Upload do zip, Install. Ou: `curl --user rokudev:<palavra-passe> --digest -F "mysubmit=Install" -F "archive=@dist/oryksa-tv-roku-demo-REAL-1.0.0.zip" http://<ip-do-roku>/plugin_install`.
4. Consola: `telnet <ip-do-roku> 8085 | tee roku-console.log` (todas as linhas `ORYKSA_TV_DEMO` ficam no ficheiro; nunca têm o token).
5. Teclas por ECP: `curl -d '' http://<ip-do-roku>:8060/keypress/Select` (também `Left`, `Right`, `Up`, `Down`, `Back`, `Info` = tecla `*`, `Home`).
6. Capturas: no instalador web, Utilities > Screenshot (1280x720), ou `curl --user rokudev:<palavra-passe> --digest -F "mysubmit=Screenshot" http://<ip-do-roku>/plugin_inspect` e depois `GET http://<ip-do-roku>/pkgs/dev.jpg` com a mesma autenticação. Gravar vídeo do ecrã com o telemóvel para a voz (o Roku não grava áudio).

Provas, com o zip REAL:

| Ponto | Passos | O que tem de aparecer |
|---|---|---|
| 1, 2 | Abrir o canal | `ORYKSA_TV_DEMO start mode=REAL platform=roku` e `config ... from_server=true voice_rev=...`; o painel e os botões com os textos do servidor |
| 3, 4, 5, 6 | `Select` em "Ouvir a apresentadora" | `tts ... status=200 ... interactions_spent=N bytes=>0` com N >= 1; ouve-se a voz; as legendas mudam com a voz (vídeo) |
| 5, 7 | `Select` outra vez na mesma linha | `tts ... cached_rev=<rev> status=204 voice_status=cached interactions_spent=N` com N >= 1; a voz toca do aparelho |
| 5 | Botão "Só legendas" | `tts ... voice=false status=204 voice_status=captions interactions_spent=N`; sem som; legendas ao ritmo de leitura |
| 5 | Conta de teste sem interações | `presenter error code=interactions_exhausted status=402` e nada aparece |
| 7 | Sair do canal (Início), voltar e repetir a mesma linha | `cached_rev=<rev>` (a fala sobreviveu) ou `cached_rev=-` (não sobreviveu: testar `cachefs:`) |
| 8, 9 | "Falar pelo telemóvel"; ler o QR com um telemóvel; falar | `phone state=waiting`, `pair ok code=...`, depois `paired`, `listening`, `phone text chars=...`; captura com o QR |
| 8 | Voltar e "Falar pelo telemóvel" de novo; ou esperar 5 minutos sem ler o QR | um código novo; ou `phone state=expired` e o botão "Tentar de novo" |
| 10 | No painel, "Escrever uma mensagem", escrever, Enviar; depois abrir e Voltar | a mensagem aparece e a resposta chega; com Voltar nada é enviado; captura do teclado |
| 11 | Enquanto ela fala: `Select`; noutra fala: `Back` | `presenter ended` logo a seguir; o canal não fecha; o foco volta ao botão (captura) |
| 12 | Mudar a língua por todas (pt-BR, pt-PT, es-MX, es-ES, fr-FR, de-DE, en-US, en-GB) | capturas com acentos certos e tamanhos legíveis do sofá |
| 13 | Um canal de teste com `<ComponentLibrary id="OryksaTV" uri="https://.../oryksa-tv-roku-lib-1.0.0.zip"/>` | `loadStatus = ready` e a apresentadora criada; anotar que nome funcionou |
| 14 | Mesmo canal com `ui_resolutions=hd` e `screenWidth=1280`, `screenHeight=720` | capturas sem texto cortado |
| 15 | Todo o percurso acima sem `BRIGHTSCRIPT: ERROR` na consola | consola limpa (`roku-console.log`) |

Só depois destas provas, com a consola gravada, as capturas e o vídeo, se pode dizer que o SDK funciona num Roku.
