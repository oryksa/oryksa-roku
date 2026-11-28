' Tests: locale, text pieces, headers, errors, request bodies and paths.

sub Tests_Logic()
    T_Begin("the platform is roku and the SDK header is roku/<version>")
    T_Eq(OryksaTv_Platform(), "roku", "platform")
    T_Eq(OryksaTv_SdkHeader(), "roku/" + OryksaTv_Version(), "X-ORYKSA-SDK")

    T_Begin("locales are normalised to BCP-47 with a hyphen")
    T_Eq(OryksaTv_NormalizeLocale("pt_BR"), "pt-BR", "pt_BR")
    T_Eq(OryksaTv_NormalizeLocale("pt-br"), "pt-BR", "pt-br")
    T_Eq(OryksaTv_NormalizeLocale("PT-BR"), "pt-BR", "PT-BR")
    T_Eq(OryksaTv_NormalizeLocale("es_419"), "es-419", "es_419")
    T_Eq(OryksaTv_NormalizeLocale("zh_hant_tw"), "zh-Hant-TW", "script and region")
    T_Eq(OryksaTv_NormalizeLocale("  en  "), "en", "spaces")
    T_Eq(OryksaTv_NormalizeLocale(""), "", "empty")
    T_Eq(OryksaTv_NormalizeLocale(invalid), "", "invalid")

    T_Begin("the chat keeps its old language codes (br for Brazil)")
    T_Eq(OryksaTv_ChatLang("pt-BR"), "br", "pt-BR")
    T_Eq(OryksaTv_ChatLang("pt_PT"), "pt", "pt-PT")
    T_Eq(OryksaTv_ChatLang("pt"), "pt", "pt")
    T_Eq(OryksaTv_ChatLang("en-US"), "en", "en-US")
    T_Eq(OryksaTv_ChatLang("es-419"), "es", "es-419")
    T_Eq(OryksaTv_ChatLang(""), "", "empty")

    T_Begin("the simulated server picks the same locales as the approved table")
    cases = {}
    cases["pt-BR"] = "pt-BR"
    cases["pt"] = "pt-PT"
    cases["pt-AO"] = "pt-PT"
    cases["es-MX"] = "es-419"
    cases["es-AR"] = "es-419"
    cases["es-US"] = "es-419"
    cases["es-419"] = "es-419"
    cases["es"] = "es-ES"
    cases["fr-CA"] = "fr-FR"
    cases["de-AT"] = "de-DE"
    cases["en-GB"] = "en-GB"
    cases["en-AU"] = "en-US"
    cases["ja-JP"] = "en-US"
    for each k in cases
        T_Eq(OryksaTv_SimResolveLocale(k), cases[k], k)
    end for

    T_Begin("subtitles: one sentence per line")
    T_Eq(OryksaTv_SubtitleLines("Olá! Sou a ORYKSA. Vamos começar?", 0), ["Olá!", "Sou a ORYKSA.", "Vamos começar?"], "lines")
    T_Eq(OryksaTv_Sentences("  Uma   frase…  Outra  "), ["Uma frase…", "Outra"], "ellipsis ends a sentence, spaces collapse")
    T_Eq(OryksaTv_SubtitleLines("", 0).Count(), 0, "empty")

    T_Begin("a long text is split under the limit at the end of sentences")
    s = ""
    for i = 0 to 11
        if i > 0 then s = s + " "
        s = s + "Esta é a frase número " + Str(i).Trim() + " da apresentadora."
    end for
    parts = OryksaTv_SplitForSpeech(s, 120)
    T_Ok(parts.Count() > 1, "more than one piece")
    allShort = true
    allEnd = true
    for each p in parts
        if Len(p) > 120 then allShort = false
        if Right(p, 1) <> "." then allEnd = false
    end for
    T_Ok(allShort, "every piece is at most 120 characters")
    T_Ok(allEnd, "every piece ends a sentence")
    T_Eq(OryksaTv_Join(parts, " "), s, "nothing is lost")

    T_Begin("a sentence longer than the limit is cut at a comma or a space")
    words = ""
    for i = 1 to 20
        words = words + "com muitas palavras "
    end for
    s = "Uma frase muito comprida, " + words + "e um fim."
    parts = OryksaTv_SplitForSpeech(s, 80)
    allShort = true
    for each p in parts
        if Len(p) > 80 then allShort = false
    end for
    T_Ok(allShort, "every piece is at most 80 characters")
    T_Eq(OryksaTv_Join(parts, " "), OryksaTv_CollapseSpaces(s), "nothing is lost")
    T_Eq(OryksaTv_SplitForSpeech("Curta.", 600), ["Curta."], "a short text is one piece")
    T_Eq(OryksaTv_SplitForSpeech("   ", 600).Count(), 0, "blank text: no piece")
    T_Ok(Len(OryksaTv_SplitForSpeech(String(700, "a") + " fim.", 600)[0]) <= 600, "a word longer than the limit is cut at the limit")

    T_Begin("the voice limit default is 600 characters")
    long = ""
    for i = 1 to 40
        long = long + "Frase número " + Str(i).Trim() + " de um texto longo para a apresentadora. "
    end for
    parts = OryksaTv_SplitForSpeech(long, invalid)
    allShort = true
    for each p in parts
        if Len(p) > 600 then allShort = false
    end for
    T_Ok(parts.Count() >= 4, "split in pieces")
    T_Ok(allShort, "every piece at most 600")

    T_Begin("reading time: about 14 characters a second, never under 1.8 s")
    T_Eq(OryksaTv_ReadingTimeMs("Olá!"), 1800, "short line")
    T_Eq(OryksaTv_ReadingTimeMs(String(70, "a")), 5000, "70 characters")

    T_Begin("each subtitle line gets its share of the voice, or the reading time")
    T_Eq(OryksaTv_SubtitleOffsetsMs(["aaaa", "bbbbbbbbbbbb"], 1600), [0, 400], "by length")
    T_Eq(OryksaTv_SubtitleOffsetsMs(["aaaa", "bbbbbbbbbbbb"], 0), [0, 1800], "length unknown")

    T_Begin("headers from GetResponseHeadersArray: any case, first value wins")
    h = OryksaTv_HeadersFromArray([{"X-ORYKSA-Interactions-Spent": " 2 "}, {"Content-Type": "audio/mpeg"}, {"x-oryksa-locale": "pt-BR"}, "junk", invalid, {"X-Oryksa-Interactions-Spent": "9"}])
    T_Eq(OryksaTv_Header(h, "x-oryksa-interactions-spent"), "2", "spent, trimmed")
    T_Eq(OryksaTv_Header(h, "X-ORYKSA-LOCALE"), "pt-BR", "locale, asked in upper case")
    T_Eq(OryksaTv_Header(h, "content-type"), "audio/mpeg", "content type")
    T_Eq(OryksaTv_Header(h, "x-oryksa-voice-rev"), invalid, "missing header")
    T_Eq(OryksaTv_Header(invalid, "x"), invalid, "no headers")
    h2 = OryksaTv_HeadersFromArray({"X-ORYKSA-Voice-Rev": "v7f3a"})
    T_Eq(OryksaTv_Header(h2, "x-oryksa-voice-rev"), "v7f3a", "an associative array (GetResponseHeaders) is read too")
    T_Eq(OryksaTv_HeadersFromArray(invalid).Count(), 0, "nothing")

    T_Begin("whole numbers from headers and JSON")
    T_Eq(OryksaTv_ToInt("1"), 1, "1")
    T_Eq(OryksaTv_ToInt(" 2 "), 2, "spaces")
    T_Eq(OryksaTv_ToInt("-1"), -1, "negative")
    T_Eq(OryksaTv_ToInt(""), invalid, "empty")
    T_Eq(OryksaTv_ToInt("1.5"), invalid, "decimal text")
    T_Eq(OryksaTv_ToInt("abc"), invalid, "letters")
    T_Eq(OryksaTv_ToInt("12x"), invalid, "digits then letters")
    T_Eq(OryksaTv_ToInt(3), 3, "integer")
    T_Eq(OryksaTv_ToInt(600.0), 600, "JSON float")
    T_Eq(OryksaTv_ToInt(invalid), invalid, "invalid")
    T_Eq(OryksaTv_ToInt(true), invalid, "Boolean")

    T_Begin("errors from the JSON body; http_<status> when it says nothing")
    e = OryksaTv_ErrorFromBody(402, "{""error"":{""code"":""interactions_exhausted"",""message"":""No interactions left."",""plan"":""free""}}")
    T_Eq(e.status, 402, "status")
    T_Eq(e.code, "interactions_exhausted", "code")
    T_Eq(e.message, "No interactions left.", "message")
    T_Eq(e.details.plan, "free", "other fields kept")
    e = OryksaTv_ErrorFromBody(502, "<html>bad gateway</html>")
    T_Eq(e.code, "http_502", "not JSON")
    e = OryksaTv_ErrorFromBody(410, "")
    T_Eq(e.code, "http_410", "empty body")

    T_Begin("the token is renewed on 401 or session_expired only")
    T_Ok(OryksaTv_ShouldRefreshToken(OryksaTv_Error(401, "unauthorized", "")), "401")
    T_Ok(OryksaTv_ShouldRefreshToken(OryksaTv_Error(403, "session_expired", "")), "session_expired")
    T_Ok(not OryksaTv_ShouldRefreshToken(OryksaTv_Error(402, "interactions_exhausted", "")), "402 is not")
    T_Ok(not OryksaTv_ShouldRefreshToken(invalid), "no error")

    T_Begin("S1: the tts body (text, locale, purpose presenter, platform)")
    b = OryksaTv_TtsBody("Olá!", "pt_br", "roku", false, true, invalid)
    T_Eq(b, {text: "Olá!", locale: "pt-BR", purpose: "presenter", platform: "roku"}, "a new line")
    b = OryksaTv_TtsBody("Olá!", "", invalid, true, true, "")
    T_Eq(b, {text: "Olá!", purpose: "presenter", platform: "roku", whisper: true}, "no locale, whisper, platform by default")
    b = OryksaTv_TtsBody("Olá!", "en-US", "roku", false, false, invalid)
    T_Eq(b.voice, false, "subtitles only: voice false")
    T_Ok(not b.DoesExist("cached"), "subtitles only: no cached")
    b = OryksaTv_TtsBody("Olá!", "en-US", "roku", false, true, "v7f3a")
    T_Eq(b.cached, true, "kept line: cached true")
    T_Eq(b.voice_rev, "v7f3a", "kept line: voice_rev")
    T_Ok(not b.DoesExist("voice"), "kept line: voice not sent")
    b = OryksaTv_TtsBody("Olá!", "en-US", "roku", false, false, "v7f3a")
    T_Ok(not b.DoesExist("cached") and not b.DoesExist("voice_rev"), "subtitles only never sends cached")
    T_Ok(Instr(1, FormatJson(OryksaTv_TtsBody("Olá!", "pt-BR", "roku", false, true, invalid)), """purpose"":""presenter""") > 0, "JSON text")

    T_Begin("S4: the public session sends platform and app_id only when given")
    b = OryksaTv_PublicSessionBody("oryk_pub_x", "conv1", invalid, "", invalid)
    T_Eq(b, {widget_token: "oryk_pub_x", conversation_id: "conv1"}, "without them")
    b = OryksaTv_PublicSessionBody("oryk_pub_x", "conv1", "Ana", "roku", "dev")
    T_Eq(b, {widget_token: "oryk_pub_x", conversation_id: "conv1", customer_name: "Ana", platform: "roku", app_id: "dev"}, "with them")
    r = OryksaTv_PublicSessionResult(201, "{""client_token"":""oryk_cs_abc""}")
    T_Ok(r.ok, "201 with a token")
    T_Eq(r.token, "oryk_cs_abc", "token")
    r = OryksaTv_PublicSessionResult(200, "{""client_token"":""oryk_cs_abc""}")
    T_Ok(not r.ok, "only a 201")
    r = OryksaTv_PublicSessionResult(403, "{""error"":{""code"":""app_not_allowed"",""message"":""No.""}}")
    T_Eq(r.error.code, "app_not_allowed", "the server's code")
    T_Eq(OryksaTv_PublicSessionResult(500, "").error.code, "public_session_failed", "no body")

    T_Begin("client.ai: the body and the answer")
    T_Eq(OryksaTv_AiBody("", "", invalid, "roku"), invalid, "needs instructions or input")
    b = OryksaTv_AiBody("Classify.", "hello", {type: "object"}, "roku")
    T_Eq(b, {instructions: "Classify.", input: "hello", schema: {type: "object"}, platform: "roku"}, "body")
    a = OryksaTv_ParseAiResult({object: "ai_result", text: "ok", json: {label: "spam"}, oryksa: {interactions_spent: 2, interactions_remaining: 40}})
    T_Eq(a.text, "ok", "text")
    T_Eq(a.json.label, "spam", "json")
    T_Eq(a.interactionsSpent, 2, "spent from the server")
    T_Eq(a.interactionsRemaining, 40, "remaining")
    T_Eq(OryksaTv_ParseAiResult({text: "x"}).interactionsSpent, 0, "not told: 0")

    T_Begin("the chat body and its answer (assistant panel)")
    items = []
    for i = 1 to 25
        items.Push("item " + Str(i).Trim())
    end for
    b = OryksaTv_ChatBody("Olá", "roku", "br", true, {screen: "home", title: "Início", items: items})
    T_Eq(b.message, "Olá", "message")
    T_Eq(b.platform, "roku", "platform in every chat")
    T_Eq(b.lang, "br", "lang")
    T_Eq(b.voice, true, "voice")
    T_Eq(b.app_context.items.Count(), 20, "at most 20 items")
    b = OryksaTv_ChatBody("Olá", "roku", "", false, invalid)
    T_Eq(b, {message: "Olá", platform: "roku"}, "nothing else")
    rep = OryksaTv_ParseReply({status: "replied", reply: "Oi!", speech: "Oi", conversation_id: "c1"})
    T_Eq(rep.reply, "Oi!", "reply")
    T_Eq(rep.speech, "Oi", "speech")
    T_Eq(OryksaTv_ParseReply({}).status, "replied", "status by default")
    last = OryksaTv_LastAssistantMessage({messages: [{role: "user", content: "a"}, {role: "assistant", content: "b"}]})
    T_Ok(last.found, "the AI answered")
    T_Eq(last.text, "b", "its text")
    T_Ok(not OryksaTv_LastAssistantMessage({messages: [{role: "user", content: "a"}]}).found, "still waiting")

    T_Begin("paths: configuration, pairing, events (wait never over 30 s)")
    T_Eq(OryksaTv_ConfigPath("pt_BR"), "/client/agent?locale=pt-BR", "config")
    T_Eq(OryksaTv_ConfigPath(""), "/client/agent", "config without locale")
    T_Eq(OryksaTv_PairPath("tvp_1 2"), "/client/tv/pair/tvp_1%202", "pair id encoded")
    T_Eq(OryksaTv_EventsPath("tvp_0123456789ab", 3, 25, 60000), "/client/tv/pair/tvp_0123456789ab/events?after=3&wait=25", "events")
    T_Eq(OryksaTv_ClampWait(60, 60000), 30, "server maximum")
    T_Eq(OryksaTv_ClampWait(25, 10000), 5, "under the time limit")
    T_Eq(OryksaTv_ClampWait(0, 60000), 1, "at least 1")
    T_Eq(OryksaTv_ClampWait(25, 3000), 1, "tiny time limit")
    T_Eq(OryksaTv_JoinUrl("https://api.oryksa.com/v1//", "/client/tts"), "https://api.oryksa.com/v1/client/tts", "base without slash")
    T_Eq(OryksaTv_JoinUrl("", "/client/tts"), "https://api.oryksa.com/v1/client/tts", "default base")

    T_Begin("the kept line's key and file (voice_rev + locale + whisper + text)")
    T_Eq(OryksaTv_CacheKey("v1", "pt-BR", false, "Olá"), "v1|pt-BR|0|Olá", "key")
    T_Eq(OryksaTv_CacheKey(invalid, "pt-BR", true, "Olá"), "-|pt-BR|1|Olá", "no revision, whisper")
    T_Eq(OryksaTv_Sha1Hex("abc"), "a9993e364706816aba3e25717850c26c9cd0d89d", "SHA-1")
    f1 = OryksaTv_CacheFileFor("tmp:/oryksa_tv_voice", OryksaTv_CacheKey("v1", "pt-BR", false, "Olá"))
    f2 = OryksaTv_CacheFileFor("tmp:/oryksa_tv_voice/", OryksaTv_CacheKey("v1", "pt-BR", true, "Olá"))
    T_Eq(Left(f1, 21), "tmp:/oryksa_tv_voice/", "under the root")
    T_Eq(Right(f1, 4), ".mp3", "an MP3")
    T_Eq(Len(f1), 21 + 40 + 4, "40 hex characters")
    T_Ok(f1 <> f2, "whisper is another file")
    T_Eq(f1, OryksaTv_CacheFileFor("tmp:/oryksa_tv_voice", "v1|pt-BR|0|Olá"), "stable")

    T_Begin("presenter commands: a text or an associative array")
    p = OryksaTv_SayParams("Olá")
    T_Eq(p.text, "Olá", "text")
    T_Eq(p.voice, true, "voice by default")
    p = OryksaTv_SayParams({text: "Oi", voice: false, whisper: true})
    T_Eq(p.voice, false, "voice false")
    T_Eq(p.whisper, true, "whisper")
    T_Eq(OryksaTv_SayParams(invalid).text, "", "nothing")

    T_Begin("sayGenerated asks for plain text in the locale, under the voice limit")
    g = OryksaTv_GeneratedInstructions("Announce round 2.", "pt-BR", 600)
    T_Ok(Left(g, 17) = "Announce round 2.", "the app's instructions first")
    T_Ok(Instr(1, g, "locale pt-BR") > 0, "the locale")
    T_Ok(Instr(1, g, "at most 600 characters") > 0, "the limit")
end sub

function OryksaTv_Join(parts as object, sep as string) as string
    out = ""
    for i = 0 to parts.Count() - 1
        if i > 0 then out = out + sep
        out = out + parts[i]
    end for
    return out
end function
