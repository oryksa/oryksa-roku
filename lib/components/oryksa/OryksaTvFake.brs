' ORYKSA TV SDK for Roku: the SIMULATED server, for the tests and the demo only.
'
' It never calls ORYKSA and never counts interactions, and its texts are samples: nothing shown
' with it proves the real server. It answers like the contract of the ORYKSA server (sections S1
' to S4 of the TV SDK design), so the same parsing code runs on its answers.
'
' The state is an associative array kept by the caller (OryksaTv.simState on the device).

function OryksaTvFake_NewState() as object
    ' spent: a SAMPLE value of X-ORYKSA-Interactions-Spent, so the charging gate lets the line
    ' through in the demo. The real number always comes from the server's cost table.
    return {pairs: 0, pairId: "", seq: 0, pstate: "waiting", phone: false, events: [], spent: "1", voiceRev: "sim-1"}
end function

' The codes of the simulated pairings, in order (the real alphabet: no I, O, 0 or 1).
function OryksaTvFake_Codes() as object
    return ["K7Q2MZ", "H4PRWX", "T9GBNE", "D3VJSL"]
end function

' The pair id of the [n]-th simulated pairing (1-based): `tvp_` and 12 hex, as the server.
function OryksaTvFake_PairIdOf(n as integer) as string
    digits = "0123456789abcdef"
    lo = n mod 256
    return "tvp_5e10000000" + Mid(digits, (lo \ 16) + 1, 1) + Mid(digits, (lo mod 16) + 1, 1)
end function

' Sample texts (English, and Portuguese of Brazil and of Portugal, never mixed): the real ones
' come from the server. Other languages use English, the only fallback language.
function OryksaTvFake_SampleTexts(locale as string) as object
    if locale = "pt-PT" then
        return {
            assistant_title: "(simulado) Fala com a ORYKSA"
            assistant_hint: "Escolhe uma pergunta ou fala pelo telemóvel"
            you: "Tu"
            thinking: "A pensar…"
            pair_title: "Fala pelo telemóvel"
            pair_step_scan: "Aponta a câmara do telemóvel para o código"
            pair_step_code: "Ou abre {url} e escreve {code}"
            pair_waiting: "À espera do telemóvel…"
            pair_connected: "Telemóvel ligado"
            pair_expired: "O código expirou"
            listening: "A ouvir…"
            phone_left: "O telemóvel desligou-se"
            open_on_phone: "Abre no telemóvel"
            retry: "Tentar de novo"
            close: "Fechar"
            error: "Não deu. Tenta de novo."
            type_message: "Escreve uma mensagem"
            send: "Enviar"
        }
    else if locale = "pt-BR" then
        return {
            assistant_title: "(simulado) Fale com a ORYKSA"
            assistant_hint: "Escolha uma pergunta ou fale pelo celular"
            you: "Você"
            thinking: "Pensando…"
            pair_title: "Fale pelo celular"
            pair_step_scan: "Aponte a câmera do celular para o código"
            pair_step_code: "Ou abra {url} e digite {code}"
            pair_waiting: "Esperando o celular…"
            pair_connected: "Celular conectado"
            pair_expired: "O código expirou"
            listening: "Ouvindo…"
            phone_left: "O celular desconectou"
            open_on_phone: "Abra no celular"
            retry: "Tentar de novo"
            close: "Fechar"
            error: "Não deu certo. Tente de novo."
            type_message: "Digitar uma mensagem"
            send: "Enviar"
        }
    end if
    t = OryksaTv_FallbackTexts()
    t.assistant_title = "(simulated) Talk to ORYKSA"
    return t
end function

' What `GET /client/agent?locale=` answers, in the server's JSON shape.
function OryksaTvFake_AgentJson(state as object, requested as dynamic) as object
    l = OryksaTv_SimResolveLocale(requested)
    sugg = ["How does it work?", "What can you do?"]
    phone = "Talk on the phone"
    if l = "pt-BR" then
        sugg = ["Como funciona?", "O que você pode fazer?"]
        phone = "Falar pelo celular"
    else if l = "pt-PT" then
        sugg = ["Como funciona?", "O que podes fazer?"]
        phone = "Falar pelo telemóvel"
    end if
    avatar = OryksaTv_DefaultAvatar()
    tvBlock = {locale: l, voice_rev: state.voiceRev, presenter: {name: "ORYKSA", avatar: avatar}, texts: OryksaTvFake_SampleTexts(l), suggestions: sugg, actions: [{id: "phone_voice", kind: "phone_voice", label: phone}], rules: {phone_voice: true, tv_mic: "auto", speak_replies: true, presenter_max_chars: 600}}
    return {name: "ORYKSA", avatar: avatar, tv: tvBlock}
end function

' The query of a path as an associative array (`after=0&wait=25`).
function OryksaTvFake_Query(q as string) as object
    out = {}
    if q = "" then return out
    for each part in q.Split("&")
        i = Instr(1, part, "=")
        if i > 0 then
            out[Left(part, i - 1).DecodeUriComponent()] = Mid(part, i + 1).DecodeUriComponent()
        else if part <> "" then
            out[part.DecodeUriComponent()] = ""
        end if
    end for
    return out
end function

' A response as the device's HTTP layer gives it. [headersArray]: as roUrlEvent's
' GetResponseHeadersArray (one-pair associative arrays, any case).
function OryksaTvFake_Response(status as integer, json as dynamic, headersArray as dynamic) as object
    text = ""
    if OryksaTv_IsAA(json) or OryksaTv_IsArr(json) then text = FormatJson(json)
    h = []
    if OryksaTv_IsArr(headersArray) then h = headersArray
    r = {status: status, headers: OryksaTv_HeadersFromArray(h), text: text, json: invalid, bytes: 0, file: "", error: invalid, cancelled: false, simWait: false}
    if status >= 400 then
        r.error = OryksaTv_ErrorFromBody(status, text)
    else if OryksaTv_IsAA(json) then
        r.json = json
    end if
    return r
end function

function OryksaTvFake_Fail(status as integer, code as string, message as string) as object
    return OryksaTvFake_Response(status, {error: {code: code, message: message}}, invalid)
end function

' Adds one phone event (in the server's JSON shape).
sub OryksaTvFake_Push(state as object, kind as string, text as dynamic, newState as dynamic)
    state.seq = state.seq + 1
    e = {seq: state.seq, type: kind, at: "2026-11-27T00:00:00Z"}
    if OryksaTv_IsStr(text) then
        e.text = text
        e.lang = "pt-PT"
        e.final = true
    end if
    state.events.Push(e)
    if OryksaTv_IsStr(newState) then state.pstate = newState
    if kind = "paired" then state.phone = true
    if kind = "phone_left" or kind = "closed" then state.phone = false
end sub

' The phone opened the page.
sub OryksaTvFake_PhoneConnects(state as object)
    OryksaTvFake_Push(state, "paired", invalid, "paired")
end sub

' The person said [text] on the phone (a `listening` then a `text` event).
sub OryksaTvFake_PhoneSays(state as object, text as string)
    OryksaTvFake_Push(state, "listening", invalid, invalid)
    OryksaTvFake_Push(state, "text", text, invalid)
end sub

' The phone closed the page.
sub OryksaTvFake_PhoneLeaves(state as object)
    OryksaTvFake_Push(state, "phone_left", invalid, invalid)
end sub

' The code expired.
sub OryksaTvFake_Expire(state as object)
    OryksaTvFake_Push(state, "expired", invalid, "expired")
end sub

' S1. As the server should: every line is charged (a sample value here); with no voice wanted,
' a line the device already has (same revision) or no voice for the locale, it only counts it
' and sends no voice (204). The simulation never has a voice, so it always answers 204.
function OryksaTvFake_Tts(state as object, body as object) as object
    l = OryksaTv_SimResolveLocale(body.locale)
    status = "unavailable"
    if OryksaTv_IsFalse(body.voice) then
        status = "captions"
    else if OryksaTv_IsTrue(body.cached) and OryksaTv_ToStr(body.voice_rev) = state.voiceRev then
        status = "cached"
    end if
    h = [{"X-ORYKSA-Interactions-Spent": state.spent}, {"X-ORYKSA-Locale": l}, {"X-ORYKSA-Voice-Rev": state.voiceRev}, {"X-ORYKSA-Voice-Status": status}]
    return OryksaTvFake_Response(204, invalid, h)
end function

' S3. A new pairing of the same TV closes the previous one.
function OryksaTvFake_Pair(state as object) as object
    state.pairs = state.pairs + 1
    state.pairId = OryksaTvFake_PairIdOf(state.pairs)
    state.seq = 0
    state.pstate = "waiting"
    state.phone = false
    state.events = []
    codes = OryksaTvFake_Codes()
    code = codes[(state.pairs - 1) mod codes.Count()]
    return OryksaTvFake_Response(201, {object: "tv_pair", pair_id: state.pairId, code: code, url: "https://oryksa.com/tv?c=" + code, short_url: "oryksa.com/tv", qr_png_url: "", expires_in: 300, events_url: "/v1/client/tv/pair/" + state.pairId + "/events"}, invalid)
end function

' S3. One answer of the long-poll. Once ended, asking past the last event is 410 pair_expired,
' as the real server. With nothing new, simWait is true: the caller waits and asks again.
function OryksaTvFake_Events(state as object, pairId as string, after as integer) as object
    if pairId <> state.pairId then return OryksaTvFake_Response(200, {object: "tv_pair_events", state: "closed", next: after, events: []}, invalid)
    ended = state.pstate = "expired" or state.pstate = "closed"
    if ended and after >= state.seq then return OryksaTvFake_Fail(410, "pair_expired", "The pairing has ended.")
    fresh = []
    for each e in state.events
        if e.seq > after then fresh.Push(e)
    end for
    nextSeq = after
    if fresh.Count() > 0 then nextSeq = fresh[fresh.Count() - 1].seq
    r = OryksaTvFake_Response(200, {object: "tv_pair_events", state: state.pstate, phone: state.phone, next: nextSeq, events: fresh}, invalid)
    if fresh.Count() = 0 and not ended then r.simWait = true
    return r
end function

' S3. Ends the pairing it names (only that one).
function OryksaTvFake_Unpair(state as object, pairId as string) as object
    if pairId = state.pairId and state.pstate <> "closed" then OryksaTvFake_Push(state, "closed", invalid, "closed")
    return OryksaTvFake_Response(204, invalid, invalid)
end function

' Answers one request {method, path, body} like the ORYKSA API would.
function OryksaTvFake_Handle(state as object, req as object) as object
    method = UCase(OryksaTv_ToStr(req.method))
    path = OryksaTv_ToStr(req.path)
    p = path
    q = ""
    i = Instr(1, path, "?")
    if i > 0 then
        q = Mid(path, i + 1)
        p = Left(path, i - 1)
    end if
    query = OryksaTvFake_Query(q)
    body = OryksaTv_Map(req.body)
    if method = "GET" and p = "/client/agent" then return OryksaTvFake_Response(200, OryksaTvFake_AgentJson(state, query["locale"]), invalid)
    if method = "POST" and p = "/client/tts" then return OryksaTvFake_Tts(state, body)
    if method = "POST" and p = "/client/chat" then
        reply = "(simulated) You said: """ + OryksaTv_ToStr(body.message) + """"
        j = {status: "replied", reply: reply, conversation_id: "conv_simulated"}
        if OryksaTv_IsTrue(body.voice) then j.speech = reply
        return OryksaTvFake_Response(200, j, invalid)
    end if
    if method = "GET" and p = "/client/messages" then return OryksaTvFake_Response(200, {messages: []}, invalid)
    if method = "POST" and p = "/client/ai" then
        src = OryksaTv_ToStr(body.input)
        if src = "" then src = OryksaTv_ToStr(body.instructions)
        return OryksaTvFake_Response(200, {object: "ai_result", text: ("(simulated) " + src).Trim(), oryksa: {interactions_spent: OryksaTv_ToInt(state.spent)}}, invalid)
    end if
    if method = "POST" and p = "/public/sessions" then return OryksaTvFake_Response(201, {client_token: "oryk_cs_simulated"}, invalid)
    if method = "POST" and p = "/client/tv/pair" then return OryksaTvFake_Pair(state)
    prefix = "/client/tv/pair/"
    if Left(p, Len(prefix)) = prefix then
        rest = Mid(p, Len(prefix) + 1)
        tail = "/events"
        if method = "GET" and Right(rest, Len(tail)) = tail then
            after = OryksaTv_ToInt(query["after"])
            if OryksaTv_IsNone(after) then after = 0
            return OryksaTvFake_Events(state, Left(rest, Len(rest) - Len(tail)).DecodeUriComponent(), after)
        end if
        if method = "DELETE" then return OryksaTvFake_Unpair(state, rest.DecodeUriComponent())
    end if
    return OryksaTvFake_Fail(404, "not_found", "Unknown endpoint (simulated server).")
end function
