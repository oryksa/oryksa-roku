' Tests: the simulated server answers like the contract (so the demo runs the same code).

sub Tests_Fake()
    T_Begin("simulated configuration: the server's JSON shape, the locale table")
    st = OryksaTvFake_NewState()
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_ConfigPath("es-MX")})
    T_Eq(r.status, 200, "200")
    c = OryksaTv_ParseConfig(r.json, "es-MX")
    T_Eq(c.locale, "es-419", "es-MX -> es-419")
    T_Ok(c.fromServer, "has a tv block")
    T_Eq(c.voiceRev, "sim-1", "voice_rev")
    T_Eq(c.actions[0].kind, "phone_voice", "phone button")
    c = OryksaTv_ParseConfig(OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_ConfigPath("pt-PT")}).json, "pt-PT")
    T_Eq(OryksaTv_Text(c, "pair_title", invalid), "Fala pelo telemóvel", "pt-PT texts")

    T_Begin("simulated tts: 204, a sample Spent header, the voice status")
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/tts", body: OryksaTv_TtsBody("Olá", "pt-BR", "roku", false, false, invalid)})
    T_Eq(r.status, 204, "204")
    T_Eq(OryksaTv_Header(r.headers, "x-oryksa-voice-status"), "captions", "subtitles only")
    T_Ok(OryksaTv_ChargeGate(OryksaTv_TtsResult(r, "pt-BR").speech).show, "passes the gate")
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/tts", body: OryksaTv_TtsBody("Olá", "pt-BR", "roku", false, true, "sim-1")})
    T_Eq(OryksaTv_Header(r.headers, "x-oryksa-voice-status"), "cached", "kept line")
    st.spent = "0"
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/tts", body: OryksaTv_TtsBody("Olá", "pt-BR", "roku", false, true, invalid)})
    T_Ok(not OryksaTv_ChargeGate(OryksaTv_TtsResult(r, "pt-BR").speech).show, "a 0 does not pass")
    st.spent = "1"

    T_Begin("simulated pairing: QR, the phone connects, says something, Stop ends it, then 410")
    st = OryksaTvFake_NewState()
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/tv/pair", body: OryksaTv_PairBody("pt-BR", "roku")})
    T_Eq(r.status, 201, "201")
    pr = OryksaTv_ParsePairing(r.json, 0).pairing
    T_Eq(pr.code, "K7Q2MZ", "first code")
    T_Eq(pr.pairId, "tvp_5e1000000001", "pair id as the server")
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_EventsPath(pr.pairId, 0, 25, 60000)})
    T_Ok(r.simWait, "nothing yet: wait")
    OryksaTvFake_PhoneConnects(st)
    OryksaTvFake_PhoneSays(st, "Como funciona?")
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_EventsPath(pr.pairId, 0, 25, 60000)})
    page = OryksaTv_ParseEventsPage(r.json, 0)
    T_Eq(page.events.Count(), 3, "paired, listening, text")
    T_Eq(page.nextSeq, 3, "next")
    T_Eq(page.phoneConnected, true, "phone connected")
    stt = "waiting"
    heard = ""
    for each e in page.events
        s = OryksaTv_PhoneOnEvent(stt, e)
        stt = s.state
        if s.text <> "" then heard = s.text
    end for
    T_Eq(heard, "Como funciona?", "the text arrives")
    T_Eq(stt, "paired", "paired")
    r = OryksaTvFake_Handle(st, {method: "DELETE", path: OryksaTv_PairPath(pr.pairId)})
    T_Eq(r.status, 204, "DELETE 204")
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_EventsPath(pr.pairId, 3, 25, 60000)})
    page = OryksaTv_ParseEventsPage(r.json, 3)
    T_Eq(page.state, "closed", "closed")
    T_Eq(OryksaTv_PhonePageEnd(page.state), "closed", "the TV stops asking")
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_EventsPath(pr.pairId, page.nextSeq, 25, 60000)})
    T_Eq(r.status, 410, "after the end: 410")
    T_Eq(OryksaTv_PhonePollError(r.error), "expired", "pair_expired")

    T_Begin("a new pairing closes the previous one; the codes follow the real alphabet")
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/tv/pair", body: {}})
    pr2 = OryksaTv_ParsePairing(r.json, 0).pairing
    T_Eq(pr2.code, "H4PRWX", "second code")
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_EventsPath(pr.pairId, 0, 25, 60000)})
    T_Eq(OryksaTv_ParseEventsPage(r.json, 0).state, "closed", "the old pairing is closed")
    OryksaTvFake_Expire(st)
    r = OryksaTvFake_Handle(st, {method: "GET", path: OryksaTv_EventsPath(pr2.pairId, 0, 25, 60000)})
    T_Eq(OryksaTv_PhonePageEnd(OryksaTv_ParseEventsPage(r.json, 0).state), "expired", "expired")

    T_Begin("simulated chat, client.ai and public session")
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/chat", body: OryksaTv_ChatBody("Oi", "roku", "br", true, invalid)})
    rep = OryksaTv_ParseReply(r.json)
    T_Eq(rep.reply, "(simulated) You said: ""Oi""", "reply")
    T_Eq(rep.speech, rep.reply, "speech when voice")
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/client/ai", body: OryksaTv_AiBody("x", "Round 2", invalid, "roku")})
    T_Eq(OryksaTv_ParseAiResult(r.json).text, "(simulated) Round 2", "ai")
    r = OryksaTvFake_Handle(st, {method: "POST", path: "/public/sessions", body: OryksaTv_PublicSessionBody("oryk_pub_x", "c", invalid, "roku", "dev")})
    T_Ok(OryksaTv_PublicSessionResult(r.status, r.text).ok, "public session")
    r = OryksaTvFake_Handle(st, {method: "GET", path: "/nope"})
    T_Eq(r.status, 404, "unknown endpoint")
end sub
