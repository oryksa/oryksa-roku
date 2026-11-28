' Tests: the presenter's lines and the charging gate (the owner's rule).
' The same functions the Task node runs (OryksaTv_PresenterSay / OryksaTv_SpeakChunk), with the
' device side (network, files, audio) replaced by a recording fake.

function T_Cfg(voiceRev as string, maxChars as integer) as object
    c = OryksaTv_FallbackConfig("es-ES")
    c.fromServer = true
    c.voiceRev = voiceRev
    c.rules.presenterMaxChars = maxChars
    return c
end function

' A 204 answer of POST /client/tts (no audio) with these headers (an array like
' GetResponseHeadersArray).
function T_R204(headers as object) as object
    return {status: 204, headers: OryksaTv_HeadersFromArray(headers), bytes: 0, file: "", error: invalid, cancelled: false}
end function

' A 200 answer with a new voice (the MP3 written to a file by the HTTP layer).
function T_R200(spent as string, rev as string) as object
    h = [{"X-ORYKSA-Interactions-Spent": spent}, {"X-ORYKSA-Locale": "es-ES"}, {"X-ORYKSA-Voice-Rev": rev}, {"Content-Type": "audio/mpeg"}]
    return {status: 200, headers: OryksaTv_HeadersFromArray(h), bytes: 4321, file: "tmp:/oryksa_tv_voice/dl_1.mp3", error: invalid, cancelled: false}
end function

function T_RErr(status as integer, code as string) as object
    body = FormatJson({error: {code: code, message: "Simulated error."}})
    return {status: status, headers: {}, bytes: 0, file: "", text: body, error: OryksaTv_ErrorFromBody(status, body), cancelled: false}
end function

' The device side of the presenter, recording everything. [answers]: the answers of the server,
' in order (the last one repeats).
function T_Env(cfg as object, answers as object) as object
    return {
        cfg: cfg
        platform: "roku"
        revByLocale: {}
        answers: answers
        bodies: []
        shown: []
        read: []
        played: []
        errors: []
        cache: {}
        gets: 0
        puts: []
        stale: 0
        current: true
        results: []
        playAnswer: invalid
        isCurrent: function() as boolean
            return m.current
        end function
        cacheGet: function(key as string) as dynamic
            m.gets = m.gets + 1
            if m.cache.DoesExist(key) then return m.cache[key]
            return invalid
        end function
        cachePut: function(key as string, file as string) as dynamic
            m.puts.Push(key)
            kept = OryksaTv_CacheFileFor("tmp:/oryksa_tv_voice", key)
            m.cache[key] = kept
            return kept
        end function
        speak: function(body as object) as object
            m.bodies.Push(body)
            i = m.bodies.Count() - 1
            if i >= m.answers.Count() then i = m.answers.Count() - 1
            return m.answers[i]
        end function
        onSpeech: function(body as object, res as object) as void
            m.results.Push(res)
        end function
        onError: function(e as object) as void
            m.errors.Push(e)
        end function
        markConfigStale: function() as void
            m.stale = m.stale + 1
        end function
        show: function(line as string) as void
            m.shown.Push(line)
        end function
        readOnly: function(lines as object) as void
            for each l in lines
                m.read.Push(l)
                m.shown.Push(l)
            end for
        end function
        play: function(file as string, lines as object) as object
            if OryksaTv_IsAA(m.playAnswer) then return m.playAnswer
            m.played.Push(file)
            for each l in lines
                m.shown.Push(l)
            end for
            return {ok: true, started: true, error: invalid}
        end function
    }
end function

function T_Spent(v as string) as object
    return [{"X-ORYKSA-Interactions-Spent": v}, {"X-ORYKSA-Locale": "es-ES"}, {"X-ORYKSA-Voice-Status": "captions"}]
end function

sub Tests_Presenter()
    T_Begin("subtitles only: the server is asked with voice false; counted (204, Spent 1) -> the subtitles show")
    env = T_Env(T_Cfg("v1", 600), [T_R204(T_Spent("1"))])
    ok = OryksaTv_PresenterSay(env, "Hola.   Hoy hablamos de viajes", false, false)
    T_Ok(ok, "said")
    T_Eq(env.bodies.Count(), 1, "one request")
    T_Eq(env.bodies[0], {text: "Hola. Hoy hablamos de viajes", locale: "es-ES", purpose: "presenter", platform: "roku", voice: false}, "the body")
    T_Eq(env.read, ["Hola.", "Hoy hablamos de viajes"], "the subtitles at reading speed")
    T_Eq(env.played.Count(), 0, "no sound")
    T_Eq(env.gets, 0, "the kept lines are not even looked at")
    T_Eq(env.errors.Count(), 0, "no error")

    T_Begin("any count of 1 or more shows the line (the number comes from the server)")
    env = T_Env(T_Cfg("v1", 600), [T_R204(T_Spent("3"))])
    OryksaTv_PresenterSay(env, "Tres.", false, false)
    T_Eq(env.shown, ["Tres."], "shown")
    T_Eq(env.results[0].speech.spent, 3, "spent read from the header")

    T_Begin("a line the server did not count (no Spent header) is not shown: not_counted")
    env = T_Env(T_Cfg("v1", 600), [T_R204([{"X-ORYKSA-Locale": "es-ES"}])])
    ok = OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes", false, false)
    T_Ok(not ok, "she stops")
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.errors.Count(), 1, "one error")
    T_Eq(env.errors[0].code, "not_counted", "code not_counted")

    T_Begin("Spent 0 is not counted: not shown, not_counted")
    env = T_Env(T_Cfg("v1", 600), [T_R204(T_Spent("0"))])
    OryksaTv_PresenterSay(env, "Hola.", false, true)
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.played.Count(), 0, "nothing played")
    T_Eq(env.errors[0].code, "not_counted", "not_counted")

    T_Begin("a Spent header that is not a number is not counted")
    env = T_Env(T_Cfg("v1", 600), [T_R204(T_Spent("one"))])
    OryksaTv_PresenterSay(env, "Hola.", false, false)
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.errors[0].code, "not_counted", "not_counted")

    T_Begin("a spoken line with a new voice but no Spent header is not shown and plays no sound")
    r = T_R200("1", "v1")
    r.headers.Delete("x-oryksa-interactions-spent")
    env = T_Env(T_Cfg("v1", 600), [r])
    OryksaTv_PresenterSay(env, "Hola.", false, true)
    T_Eq(env.played.Count(), 0, "no sound")
    T_Eq(env.shown.Count(), 0, "no subtitle")
    T_Eq(env.puts.Count(), 0, "not kept either")
    T_Eq(env.errors[0].code, "not_counted", "not_counted")

    T_Begin("voice_unavailable as an error: the line is not counted, so not shown")
    env = T_Env(T_Cfg("v1", 600), [T_RErr(503, "voice_unavailable")])
    OryksaTv_PresenterSay(env, "Hola.", false, true)
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.errors[0].code, "not_counted", "not_counted")

    T_Begin("no interactions left (402): nothing shown, the next pieces are not asked")
    long = ""
    for i = 0 to 29
        long = long + "Frase número " + Str(i).Trim() + " de un texto largo para la presentadora. "
    end for
    env = T_Env(T_Cfg("v1", 600), [T_RErr(402, "interactions_exhausted")])
    ok = OryksaTv_PresenterSay(env, long, false, true)
    T_Ok(OryksaTv_SplitForSpeech(long, 600).Count() > 1, "the text has several pieces")
    T_Ok(not ok, "she stops")
    T_Eq(env.bodies.Count(), 1, "she stops at the first piece not counted")
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.errors[0].code, "interactions_exhausted", "the server's code")
    T_Eq(env.errors[0].status, 402, "402")

    T_Begin("a network error: nothing shown")
    env = T_Env(T_Cfg("v1", 600), [{status: 0, headers: {}, bytes: 0, file: "", error: OryksaTv_Error(0, "network_error", "Could not reach ORYKSA."), cancelled: false}])
    OryksaTv_PresenterSay(env, "Hola.", false, true)
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.errors[0].code, "network_error", "the error")

    T_Begin("a new voice (200 with MP3, Spent 1) is kept under the server's revision and played")
    env = T_Env(T_Cfg("v1", 600), [T_R200("1", "v1")])
    OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes.", false, true)
    T_Ok(not env.bodies[0].DoesExist("cached"), "first time: not cached")
    T_Eq(env.puts, [OryksaTv_CacheKey("v1", "es-ES", false, "Hola. Hoy hablamos de viajes.")], "kept under voice_rev|locale|whisper|text")
    T_Eq(env.played, [OryksaTv_CacheFileFor("tmp:/oryksa_tv_voice", env.puts[0])], "the kept file plays")
    T_Eq(env.shown, ["Hola.", "Hoy hablamos de viajes."], "with the subtitles")
    T_Eq(env.stale, 0, "same revision as the configuration")

    T_Begin("the same line again is asked again with cached + voice_rev; a 204 cached plays the kept voice")
    env.answers = [T_R204([{"X-ORYKSA-Interactions-Spent": "1"}, {"X-ORYKSA-Voice-Rev": "v1"}, {"X-ORYKSA-Voice-Status": "cached"}])]
    env.bodies = []
    env.played = []
    env.puts = []
    OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes.", false, true)
    T_Eq(env.bodies.Count(), 1, "asked again: each time she says it, it is charged")
    T_Eq(env.bodies[0].cached, true, "cached true")
    T_Eq(env.bodies[0].voice_rev, "v1", "voice_rev")
    T_Eq(env.puts.Count(), 0, "no new file")
    T_Eq(env.played.Count(), 1, "the kept voice plays")

    T_Begin("a kept line the server refuses (402) does not play")
    env.answers = [T_RErr(402, "interactions_exhausted")]
    env.played = []
    env.shown = []
    env.errors = []
    OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes.", false, true)
    T_Eq(env.played.Count(), 0, "the kept voice does not play")
    T_Eq(env.shown.Count(), 0, "no subtitle")
    T_Eq(env.errors[0].status, 402, "402")

    T_Begin("a kept line answered without Spent does not play")
    env.answers = [T_R204([{"X-ORYKSA-Voice-Status": "cached"}])]
    env.errors = []
    OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes.", false, true)
    T_Eq(env.played.Count(), 0, "not played")
    T_Eq(env.errors[0].code, "not_counted", "not_counted")

    T_Begin("today's server does not know cached yet: it sends the voice again, which plays")
    env.answers = [T_R200("1", "v1")]
    env.errors = []
    env.bodies = []
    OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes.", false, true)
    T_Eq(env.bodies[0].cached, true, "asked as cached")
    T_Eq(env.played.Count(), 1, "the new voice plays")
    T_Eq(env.errors.Count(), 0, "no error")

    T_Begin("subtitles only never sends cached, even for a kept line")
    env.answers = [T_R204(T_Spent("1"))]
    env.bodies = []
    env.played = []
    env.read = []
    OryksaTv_PresenterSay(env, "Hola. Hoy hablamos de viajes.", false, false)
    T_Eq(env.bodies[0].voice, false, "voice false")
    T_Ok(not env.bodies[0].DoesExist("cached"), "no cached")
    T_Eq(env.played.Count(), 0, "no sound")
    T_Eq(env.read.Count(), 2, "subtitles only")

    T_Begin("a server without voice_rev in the configuration: the revision of the first answer keys the kept line")
    env = T_Env(T_Cfg("", 600), [T_R200("1", "r9")])
    OryksaTv_PresenterSay(env, "Buenas noches.", false, true)
    T_Eq(env.revByLocale["es-ES"], "r9", "revision kept for the locale")
    T_Eq(env.puts, [OryksaTv_CacheKey("r9", "es-ES", false, "Buenas noches.")], "kept under r9")
    T_Eq(env.stale, 0, "no configuration revision to compare")
    env.answers = [T_R204([{"X-ORYKSA-Interactions-Spent": "1"}, {"X-ORYKSA-Voice-Status": "cached"}])]
    OryksaTv_PresenterSay(env, "Buenas noches.", false, true)
    T_Eq(env.bodies[1].cached, true, "said again: known as kept")
    T_Eq(env.bodies[1].voice_rev, "r9", "with that revision")

    T_Begin("a voice that does not match the configuration makes it read again")
    env = T_Env(T_Cfg("v1", 600), [T_R200("1", "v2")])
    OryksaTv_PresenterSay(env, "Hola.", false, true)
    T_Eq(env.stale, 1, "configuration marked stale")
    T_Eq(env.puts, [OryksaTv_CacheKey("v2", "es-ES", false, "Hola.")], "kept under the new revision")

    T_Begin("whisper goes in the body and in the key")
    env = T_Env(T_Cfg("v1", 600), [T_R200("1", "v1")])
    OryksaTv_PresenterSay(env, "Hola.", true, true)
    T_Eq(env.bodies[0].whisper, true, "whisper")
    T_Eq(env.puts, [OryksaTv_CacheKey("v1", "es-ES", true, "Hola.")], "key with whisper")

    T_Begin("a text longer than the server limit is sent in pieces, each charged")
    long = ""
    for i = 0 to 11
        long = long + "Esta es la frase " + Str(i).Trim() + " de la presentadora. "
    end for
    env = T_Env(T_Cfg("v1", 120), [T_R204(T_Spent("1"))])
    OryksaTv_PresenterSay(env, long, false, false)
    T_Ok(env.bodies.Count() > 1, "several requests")
    allShort = true
    for each b in env.bodies
        if Len(b.text) > 120 then allShort = false
    end for
    T_Ok(allShort, "each at most the limit")
    T_Eq(env.read.Count(), 12, "every sentence shown")

    T_Begin("stopped while the server answers: nothing shown, no error")
    env = T_Env(T_Cfg("v1", 600), [{status: 0, headers: {}, bytes: 0, file: "", error: invalid, cancelled: true}])
    ok = OryksaTv_PresenterSay(env, "Hola.", false, true)
    T_Ok(not ok, "ends")
    T_Eq(env.shown.Count(), 0, "nothing shown")
    T_Eq(env.errors.Count(), 0, "no error")

    T_Begin("given another text meanwhile (not current any more): the old line is not shown")
    env = T_Env(T_Cfg("v1", 600), [T_R204(T_Spent("1"))])
    env.current = false
    OryksaTv_PresenterSay(env, "Hola.", false, false)
    T_Eq(env.bodies.Count(), 0, "not even asked")
    T_Eq(env.shown.Count(), 0, "nothing shown")

    T_Begin("the voice fails before it starts: the error is told and the subtitles show at reading speed")
    env = T_Env(T_Cfg("v1", 600), [T_R200("1", "v1")])
    env.playAnswer = {ok: false, started: false, error: OryksaTv_Error(0, "audio_error", "Simulated.")}
    OryksaTv_PresenterSay(env, "Hola. Adiós.", false, true)
    T_Eq(env.errors[0].code, "audio_error", "error")
    T_Eq(env.read, ["Hola.", "Adiós."], "subtitles at reading speed")

    T_Begin("an empty text asks nothing")
    env = T_Env(T_Cfg("v1", 600), [T_R204(T_Spent("1"))])
    T_Ok(OryksaTv_PresenterSay(env, "  ", false, true), "ok")
    T_Eq(env.bodies.Count(), 0, "nothing asked")

    T_Begin("with the simulated server: a line is charged (sample header) and shown as subtitles")
    state = OryksaTvFake_NewState()
    env = T_Env(OryksaTv_ParseConfig(OryksaTvFake_AgentJson(state, "pt-BR"), "pt-BR"), [])
    env.fake = state
    env.speak = function(body as object) as object
        m.bodies.Push(body)
        return OryksaTvFake_Handle(m.fake, {method: "POST", path: "/client/tts", body: body})
    end function
    OryksaTv_PresenterSay(env, "Olá! Eu sou a ORYKSA.", false, true)
    T_Eq(env.read, ["Olá!", "Eu sou a ORYKSA."], "shown")
    T_Eq(env.results[0].speech.voiceStatus, "unavailable", "no voice in the simulation")
    T_Eq(env.bodies[0].locale, "pt-BR", "locale from the simulated configuration")
end sub
