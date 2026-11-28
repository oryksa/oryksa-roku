' Tests: S3, the phone as the microphone (pairing, events, the state machine).

sub Tests_Phone()
    T_Begin("reads the pairing")
    r = OryksaTv_ParsePairing({pair_id: "tvp_9f2c41d0", code: "K7Q2MZ", url: "https://oryksa.com/tv?c=K7Q2MZ", short_url: "oryksa.com/tv", qr_png_url: "https://api.oryksa.com/v1/public/tv/qr/K7Q2MZ.png", expires_in: 300}, 1000)
    T_Ok(r.ok, "ok")
    p = r.pairing
    T_Eq(p.pairId, "tvp_9f2c41d0", "pair_id")
    T_Eq(p.code, "K7Q2MZ", "code")
    T_Eq(p.shortUrl, "oryksa.com/tv", "short_url")
    T_Eq(p.qrPngUrl, "https://api.oryksa.com/v1/public/tv/qr/K7Q2MZ.png", "qr_png_url")
    T_Eq(p.expiresAtSec, 1300, "expires 300 s later")
    r = OryksaTv_ParsePairing({pair_id: "tvp_1", code: "H4PRWX", url: "https://oryksa.com/tv?c=H4PRWX"}, 0)
    T_Eq(r.pairing.shortUrl, "https://oryksa.com/tv?c=H4PRWX", "short_url defaults to url")
    T_Eq(r.pairing.expiresIn, 300, "expires_in defaults to 300")
    T_Eq(r.pairing.qrPngUrl, "", "no QR: the TV shows the code only")

    T_Begin("a pairing without id or code is refused")
    T_Ok(not OryksaTv_ParsePairing({code: "X"}, 0).ok, "no pair_id")
    T_Ok(not OryksaTv_ParsePairing({pair_id: "x"}, 0).ok, "no code")
    T_Eq(OryksaTv_ParsePairing(invalid, 0).error.code, "bad_pairing", "nothing")

    T_Begin("reads a page of events; next follows the highest seq; unknown types are kept as unknown")
    j = ParseJson("{""state"":""paired"",""next"":2,""events"":[{""seq"":1,""type"":""paired""},{""seq"":2,""type"":""listening""},{""seq"":3,""type"":""text"",""text"":""Como funciona?"",""lang"":""pt-BR"",""final"":true},{""seq"":4,""type"":""hologram""}]}")
    page = OryksaTv_ParseEventsPage(j, 0)
    T_Eq(page.state, "paired", "state")
    T_Eq(page.nextSeq, 4, "next")
    kinds = []
    for each e in page.events
        kinds.Push(e.kind)
    end for
    T_Eq(kinds, ["paired", "listening", "text", "unknown"], "kinds")
    T_Eq(page.events[2].text, "Como funciona?", "text")
    T_Eq(page.events[2].lang, "pt-BR", "lang")
    T_Eq(page.events[2].isFinal, true, "final")

    T_Begin("the real S3 answer: object, phone and events_url are read or ignored")
    page = OryksaTv_ParseEventsPage({object: "tv_pair_events", state: "paired", phone: true, next: 1, events: [{seq: 1, type: "paired"}]}, 0)
    T_Eq(page.phoneConnected, true, "phone")
    T_Eq(OryksaTv_ParseEventsPage({state: "waiting"}, 0).phoneConnected, invalid, "phone not told")
    T_Ok(OryksaTv_ParsePairing({pair_id: "tvp_0123456789ab", code: "K7Q2MZ", url: "https://oryksa.com/tv?c=K7Q2MZ", events_url: "/v1/client/tv/pair/tvp_0123456789ab/events"}, 0).ok, "events_url ignored")

    T_Begin("an empty long-poll answer keeps after")
    page = OryksaTv_ParseEventsPage({state: "waiting", events: []}, 7)
    T_Eq(page.nextSeq, 7, "after kept")
    T_Eq(page.events.Count(), 0, "no events")
    T_Eq(OryksaTv_ParseEventsPage(invalid, 2).state, "waiting", "nothing: waiting")

    T_Begin("the phone's state follows its events; the final text arrives once")
    st = "waiting"
    texts = []
    seqOfStates = []
    evs = [{seq: 1, kind: "paired"}, {seq: 2, kind: "listening"}, {seq: 3, kind: "text", text: "  Olá TV  ", isFinal: true}, {seq: 4, kind: "listening"}, {seq: 5, kind: "stopped"}, {seq: 6, kind: "text", text: "parcial", isFinal: false}, {seq: 7, kind: "unknown"}, {seq: 8, kind: "phone_left"}]
    for each e in evs
        s = OryksaTv_PhoneOnEvent(st, e)
        st = s.state
        seqOfStates.Push(st)
        if s.text <> "" then texts.Push(s.text)
        T_Ok(not s.ended, "not ended at " + e.kind)
    end for
    T_Eq(seqOfStates, ["paired", "listening", "paired", "listening", "paired", "paired", "paired", "phone_left"], "states")
    T_Eq(texts, ["Olá TV"], "texts (trimmed, final only)")
    T_Ok(OryksaTv_PhoneOnEvent("waiting", {kind: "expired"}).ended, "expired ends")
    T_Eq(OryksaTv_PhoneOnEvent("paired", {kind: "closed"}).state, "closed", "closed ends")

    T_Begin("after a failed events request: 410 expired, 404 closed, the rest retried")
    T_Eq(OryksaTv_PhonePollError(OryksaTv_Error(410, "pair_expired", "")), "expired", "410")
    T_Eq(OryksaTv_PhonePollError(OryksaTv_Error(400, "pair_expired", "")), "expired", "pair_expired")
    T_Eq(OryksaTv_PhonePollError(OryksaTv_Error(404, "x", "")), "closed", "404")
    T_Eq(OryksaTv_PhonePollError(OryksaTv_Error(0, "network_error", "")), "retry", "network")
    T_Eq(OryksaTv_PhonePollError(OryksaTv_Error(429, "rate_limited", "")), "retry", "429")
    T_Eq(OryksaTv_PhonePageEnd("expired"), "expired", "page expired")
    T_Eq(OryksaTv_PhonePageEnd("closed"), "closed", "page closed")
    T_Eq(OryksaTv_PhonePageEnd("paired"), "", "page goes on")

    T_Begin("active, the card's status, the QR and the retry button")
    for each s in ["creating", "waiting", "paired", "listening", "phone_left"]
        T_Ok(OryksaTv_PhoneIsActive(s), s + " is active")
    end for
    for each s in ["idle", "expired", "closed", "error", ""]
        T_Ok(not OryksaTv_PhoneIsActive(s), s + " is not active")
    end for
    T_Eq(OryksaTv_PairStatusKey("waiting"), "pair_waiting", "waiting")
    T_Eq(OryksaTv_PairStatusKey("creating"), "pair_waiting", "creating")
    T_Eq(OryksaTv_PairStatusKey("paired"), "pair_connected", "paired")
    T_Eq(OryksaTv_PairStatusKey("listening"), "listening", "listening")
    T_Eq(OryksaTv_PairStatusKey("phone_left"), "phone_left", "phone left")
    T_Eq(OryksaTv_PairStatusKey("expired"), "pair_expired", "expired")
    T_Eq(OryksaTv_PairStatusKey("error"), "error", "error")
    pr = {code: "K7Q2MZ"}
    T_Ok(OryksaTv_PairShowsQr("waiting", pr), "QR while waiting")
    T_Ok(not OryksaTv_PairShowsQr("paired", pr), "no QR once paired")
    T_Ok(not OryksaTv_PairShowsQr("expired", pr), "no QR once expired")
    T_Ok(not OryksaTv_PairShowsQr("waiting", invalid), "no pairing yet")
    T_Ok(OryksaTv_PairEnded("phone_left"), "retry when the phone left")
    T_Ok(not OryksaTv_PairEnded("paired"), "no retry while paired")
    T_Eq(OryksaTv_PanelPhoneStatusKey("listening"), "listening", "panel: listening")
    T_Eq(OryksaTv_PanelPhoneStatusKey("waiting"), "", "panel: nothing while waiting")
    T_Eq(OryksaTv_SpacedCode("K7Q2MZ"), "K 7 Q 2 M Z", "code with spaces")
end sub
