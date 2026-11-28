' ORYKSA TV SDK for Roku: the pure logic.
'
' No SceneGraph node, no network and no file here: these functions run on any thread (render
' thread or Task) and in the off-device tests (npm test). They behave like the Flutter and
' Android TV SDKs of ORYKSA, which were proven against the real ORYKSA server.
'
' Rule kept everywhere: a value that may be a string, a number or a Boolean is never compared
' with invalid (on a Roku that is a "Type Mismatch" crash); its type is checked first.

function OryksaTv_Version() as string
    return "1.0.0"
end function

function OryksaTv_DefaultBase() as string
    return "https://api.oryksa.com/v1"
end function

function OryksaTv_DefaultAvatar() as string
    return "https://oryksa.com/assets/img/avatar_official_oryksa.png"
end function

' The value sent as `platform` by this SDK.
function OryksaTv_Platform() as string
    return "roku"
end function

' ---------------------------------------------------------------------------------------------
' Types
' ---------------------------------------------------------------------------------------------

function OryksaTv_IsStr(v as dynamic) as boolean
    t = type(v)
    return t = "String" or t = "roString"
end function

function OryksaTv_IsAA(v as dynamic) as boolean
    return type(v) = "roAssociativeArray"
end function

function OryksaTv_IsArr(v as dynamic) as boolean
    return type(v) = "roArray"
end function

function OryksaTv_IsBool(v as dynamic) as boolean
    t = type(v)
    return t = "Boolean" or t = "roBoolean"
end function

function OryksaTv_IsNum(v as dynamic) as boolean
    t = type(v)
    return t = "Integer" or t = "roInt" or t = "roInteger" or t = "Float" or t = "roFloat" or t = "Double" or t = "roDouble" or t = "LongInteger" or t = "roLongInteger"
end function

function OryksaTv_IsNone(v as dynamic) as boolean
    t = type(v)
    return t = "Invalid" or t = "roInvalid" or t = "<uninitialized>"
end function

function OryksaTv_IsTrue(v as dynamic) as boolean
    if OryksaTv_IsBool(v) then return v
    return false
end function

function OryksaTv_IsFalse(v as dynamic) as boolean
    if OryksaTv_IsBool(v) then return not v
    return false
end function

' A string with something in it (after trimming).
function OryksaTv_HasText(v as dynamic) as boolean
    if not OryksaTv_IsStr(v) then return false
    return v.Trim() <> ""
end function

' The trimmed string, or [fallback] when [v] is not a string or is blank.
function OryksaTv_TextOr(v as dynamic, fallback as dynamic) as dynamic
    if OryksaTv_HasText(v) then return v.Trim()
    return fallback
end function

' Any JSON value as text (like Dart's toString): invalid is "".
function OryksaTv_ToStr(v as dynamic) as string
    if OryksaTv_IsStr(v) then return v
    if OryksaTv_IsNone(v) then return ""
    if OryksaTv_IsBool(v) then
        if v then return "true"
        return "false"
    end if
    t = type(v)
    if t = "Integer" or t = "roInt" or t = "roInteger" or t = "LongInteger" or t = "roLongInteger" then return Str(v).Trim()
    if OryksaTv_IsNum(v) then
        if v = Fix(v) and v < 2147483647 and v > -2147483647 then return Str(Fix(v)).Trim()
        return Str(v).Trim()
    end if
    return ""
end function

' A whole number from a JSON number or a string of digits (like Dart's int.tryParse), or invalid.
function OryksaTv_ToInt(v as dynamic) as dynamic
    if OryksaTv_IsNum(v) then return Fix(v)
    if not OryksaTv_IsStr(v) then return invalid
    s = v.Trim()
    n = Len(s)
    if n = 0 then return invalid
    first = 1
    sign = Left(s, 1)
    if sign = "-" or sign = "+" then first = 2
    if first > n then return invalid
    for i = first to n
        c = Asc(Mid(s, i, 1))
        if c < 48 or c > 57 then return invalid
    end for
    if n - first + 1 > 9 then return invalid
    return s.ToInt()
end function

' The value of [key] in [aa], or invalid when [aa] is not an associative array.
function OryksaTv_Get(aa as dynamic, key as string) as dynamic
    if not OryksaTv_IsAA(aa) then return invalid
    return aa[key]
end function

' [v] when it is an associative array, otherwise an empty one.
function OryksaTv_Map(v as dynamic) as object
    if OryksaTv_IsAA(v) then return v
    return {}
end function

' [v] when it is an array, otherwise an empty one.
function OryksaTv_List(v as dynamic) as object
    if OryksaTv_IsArr(v) then return v
    return []
end function

' ParseJson that never fails: invalid for an empty or broken text.
function OryksaTv_ParseJson(text as dynamic) as dynamic
    if not OryksaTv_IsStr(text) then return invalid
    s = text.Trim()
    if s = "" then return invalid
    c = Left(s, 1)
    if c <> "{" and c <> "[" then return invalid
    return ParseJson(s)
end function

' [n] random lower-case hex characters (a conversation id saved on the device, for example).
function OryksaTv_RandomHex(n as integer) as string
    digits = "0123456789abcdef"
    out = ""
    for i = 1 to n
        out = out + Mid(digits, Rnd(16), 1)
    end for
    return out
end function

' ---------------------------------------------------------------------------------------------
' Locale
' ---------------------------------------------------------------------------------------------

' `pt_BR`, `pt-br`, `PT-BR` -> `pt-BR`; `zh_hant_tw` -> `zh-Hant-TW`. Empty stays empty.
function OryksaTv_NormalizeLocale(raw as dynamic) as string
    s = OryksaTv_ToStr(raw).Trim().Replace("_", "-")
    parts = []
    for each p in s.Split("-")
        if p <> "" then parts.Push(p)
    end for
    if parts.Count() = 0 then return ""
    out = LCase(parts[0])
    for i = 1 to parts.Count() - 1
        p = parts[i]
        if Len(p) = 4 then
            out = out + "-" + UCase(Left(p, 1)) + LCase(Mid(p, 2))
        else
            out = out + "-" + UCase(p)
        end if
    end for
    return out
end function

' The language code the chat endpoint has always taken: `pt-BR` is `br`, any other Portuguese
' is `pt`, the rest is the language code (`en`, `es`, `fr`...).
function OryksaTv_ChatLang(locale as dynamic) as string
    l = OryksaTv_NormalizeLocale(locale)
    if l = "" then return ""
    lang = l.Split("-")[0]
    if lang = "pt" then
        if l = "pt-BR" then return "br"
        return "pt"
    end if
    return lang
end function

' The locale the ORYKSA server chooses for [requested] (the approved voice table: 8 locales, the
' rest English of the USA). Used by the simulated server and the demo only: the real choice is
' always the server's (it says it in `tv.locale` and `X-ORYKSA-Locale`).
function OryksaTv_SimResolveLocale(requested as dynamic) as string
    l = OryksaTv_NormalizeLocale(requested)
    parts = l.Split("-")
    lang = parts[0]
    region = ""
    if parts.Count() > 1 then region = parts[parts.Count() - 1]
    if lang = "pt" then
        if region = "BR" then return "pt-BR"
        return "pt-PT"
    else if lang = "es" then
        latam = {MX: 1, AR: 1, CO: 1, CL: 1, PE: 1, VE: 1, EC: 1, GT: 1, CU: 1, BO: 1, DO: 1, HN: 1, PY: 1, SV: 1, NI: 1, CR: 1, PA: 1, UY: 1, PR: 1, US: 1}
        latam["419"] = 1
        if region <> "" and latam.DoesExist(region) then return "es-419"
        return "es-ES"
    else if lang = "fr" then
        return "fr-FR"
    else if lang = "de" then
        return "de-DE"
    else if lang = "en" then
        if region = "GB" then return "en-GB"
        return "en-US"
    end if
    return "en-US"
end function

' ---------------------------------------------------------------------------------------------
' Text for the voice and the subtitles
' ---------------------------------------------------------------------------------------------

' Every run of white space becomes one space; the ends are trimmed.
function OryksaTv_CollapseSpaces(text as dynamic) as string
    if not OryksaTv_IsStr(text) then return ""
    r = CreateObject("roRegex", "\s+", "")
    return r.ReplaceAll(text, " ").Trim()
end function

' The sentences of [text] (a sentence ends at `.`, `!`, `?` or `…`, which it keeps).
function OryksaTv_Sentences(text as dynamic) as object
    t = OryksaTv_CollapseSpaces(text)
    out = []
    if t = "" then return out
    cur = ""
    for each w in t.Split(" ")
        if cur = "" then
            cur = w
        else
            cur = cur + " " + w
        end if
        e = Right(w, 1)
        if e = "." or e = "!" or e = "?" or e = "…" then
            out.Push(cur)
            cur = ""
        end if
    end for
    if cur <> "" then out.Push(cur)
    return out
end function

' The last place (0-based) where [pat] starts at or before [fromIndex] in [s], or -1.
function OryksaTv_LastIndexOf(s as string, pat as string, fromIndex as integer) as integer
    n = Len(s)
    p = Len(pat)
    i = fromIndex
    if i > n - p then i = n - p
    while i >= 0
        if Mid(s, i + 1, p) = pat then return i
        i = i - 1
    end while
    return -1
end function

' Cuts one sentence into pieces of at most [maxLen] characters: at a comma when there is one
' far enough, otherwise at a space.
function OryksaTv_Cut(s as string, maxLen as integer) as object
    if Len(s) <= maxLen then return [s]
    out = []
    rest = s
    while Len(rest) > maxLen
        at = OryksaTv_LastIndexOf(rest, ", ", maxLen)
        if at > maxLen \ 3 then
            at = at + 1 ' the comma stays on the first piece
        else
            at = OryksaTv_LastIndexOf(rest, " ", maxLen)
            if at <= 0 then at = maxLen
        end if
        out.Push(Left(rest, at).Trim())
        rest = Mid(rest, at + 1).Trim()
    end while
    if rest <> "" then out.Push(rest)
    return out
end function

' Splits [text] into pieces of at most [maxLen] characters for the voice (the server speaks up
' to 600 at a time): at the end of a sentence when possible, then at a comma, then at a space.
function OryksaTv_SplitForSpeech(text as dynamic, maxLen as dynamic) as object
    t = OryksaTv_CollapseSpaces(text)
    if t = "" then return []
    limit = OryksaTv_ToInt(maxLen)
    if OryksaTv_IsNone(limit) then limit = 600
    if limit < 1 then limit = 600
    if Len(t) <= limit then return [t]
    out = []
    cur = ""
    for each s in OryksaTv_Sentences(t)
        for each piece in OryksaTv_Cut(s, limit)
            if cur = "" then
                cur = piece
            else if Len(cur) + 1 + Len(piece) <= limit then
                cur = cur + " " + piece
            else
                out.Push(cur)
                cur = piece
            end if
        end for
    end for
    if cur <> "" then out.Push(cur)
    return out
end function

' The subtitle lines of [text]: one sentence per line, sentences longer than [maxLen]
' characters (90 when 0) cut at a comma or a space.
function OryksaTv_SubtitleLines(text as dynamic, maxLen as integer) as object
    limit = maxLen
    if limit < 1 then limit = 90
    out = []
    for each s in OryksaTv_Sentences(text)
        for each piece in OryksaTv_Cut(s, limit)
            out.Push(piece)
        end for
    end for
    return out
end function

' How long a subtitle stays on screen when there is no voice: about 14 characters a second,
' never under 1.8 s.
function OryksaTv_ReadingTimeMs(line as dynamic) as integer
    ms = Int(Len(OryksaTv_ToStr(line)) * 1000 / 14 + 0.5)
    if ms < 1800 then return 1800
    return ms
end function

' When each subtitle line shows, in ms from the start of the voice: each line gets its share of
' the audio by length, or the reading time of the lines before it when the length is not known.
function OryksaTv_SubtitleOffsetsMs(lines as object, durationMs as dynamic) as object
    total = 0
    for each l in lines
        total = total + Len(l)
    end for
    if total < 1 then total = 1
    d = OryksaTv_ToInt(durationMs)
    if OryksaTv_IsNone(d) then d = 0
    out = []
    acc = 0
    readAcc = 0
    for each l in lines
        if d > 0 then
            out.Push(Int(d * acc / total + 0.5))
        else
            out.Push(readAcc)
        end if
        acc = acc + Len(l)
        readAcc = readAcc + OryksaTv_ReadingTimeMs(l)
    end for
    return out
end function

' ---------------------------------------------------------------------------------------------
' HTTP: headers, errors, paths, bodies
' ---------------------------------------------------------------------------------------------

' The response headers with lower-case names, from roUrlEvent.GetResponseHeadersArray() (an
' array of one-pair associative arrays, which works for any status, also 204 and 4xx). An
' associative array (GetResponseHeaders) is read too. The first value of a repeated name wins.
function OryksaTv_HeadersFromArray(arr as dynamic) as object
    out = {}
    items = []
    if OryksaTv_IsArr(arr) then
        items = arr
    else if OryksaTv_IsAA(arr) then
        items = [arr]
    end if
    for each item in items
        if OryksaTv_IsAA(item) then
            for each k in item
                name = LCase(OryksaTv_ToStr(k).Trim())
                if name <> "" and not out.DoesExist(name) then out[name] = OryksaTv_ToStr(item[k]).Trim()
            end for
        end if
    end for
    return out
end function

' One header by name, in any case, or invalid.
function OryksaTv_Header(headers as dynamic, name as string) as dynamic
    if not OryksaTv_IsAA(headers) then return invalid
    want = LCase(name)
    if headers.DoesExist(want) then
        v = headers[want]
        if OryksaTv_IsStr(v) then return v
    end if
    for each k in headers
        if LCase(k) = want and OryksaTv_IsStr(headers[k]) then return headers[k]
    end for
    return invalid
end function

' An ORYKSA error: {status, code, message, details}.
function OryksaTv_Error(status as dynamic, code as string, message as string) as object
    s = OryksaTv_ToInt(status)
    if OryksaTv_IsNone(s) then s = 0
    return {status: s, code: code, message: message, details: {}}
end function

' The error of a failed answer: `{"error": {"code": "...", "message": "..."}}`, or
' `http_<status>` when the body says nothing.
function OryksaTv_ErrorFromBody(status as integer, body as dynamic) as object
    j = body
    if OryksaTv_IsStr(body) then j = OryksaTv_ParseJson(body)
    e = OryksaTv_Map(OryksaTv_Get(j, "error"))
    code = OryksaTv_TextOr(e["code"], "http_" + Str(status).Trim())
    msg = OryksaTv_TextOr(e["message"], "Request failed with HTTP " + Str(status).Trim())
    details = {}
    for each k in e
        if k <> "code" and k <> "message" then details[k] = e[k]
    end for
    err = OryksaTv_Error(status, code, msg)
    err.details = details
    return err
end function

' True when the session token must be renewed (an expired token: 401 or `session_expired`).
function OryksaTv_ShouldRefreshToken(err as dynamic) as boolean
    if not OryksaTv_IsAA(err) then return false
    if OryksaTv_ToStr(err.code) = "session_expired" then return true
    return OryksaTv_ToInt(err.status) = 401
end function

' [v] for a URL query or path part.
function OryksaTv_Encode(v as dynamic) as string
    return OryksaTv_ToStr(v).EncodeUriComponent()
end function

' [base] (no slash at the end) + [path].
function OryksaTv_JoinUrl(base as dynamic, path as string) as string
    b = OryksaTv_TextOr(base, OryksaTv_DefaultBase())
    while Right(b, 1) = "/"
        b = Left(b, Len(b) - 1)
    end while
    return b + path
end function

' Value of the `X-ORYKSA-SDK` header.
function OryksaTv_SdkHeader() as string
    return "roku/" + OryksaTv_Version()
end function

' S1. The body of `POST /client/tts` for one presenter line. Asked EVERY time she says or
' shows a line, also a repeated line and a subtitles-only line: each time it is charged.
' [voice] false: subtitles only (`"voice": false`). [cachedRev]: the device already has this line
' with that voice revision (`"cached": true` and `"voice_rev"`), so the server can charge it
' without making the voice again.
function OryksaTv_TtsBody(text as string, locale as dynamic, platform as dynamic, whisper as boolean, voice as boolean, cachedRev as dynamic) as object
    l = OryksaTv_NormalizeLocale(locale)
    b = {text: text, purpose: "presenter", platform: OryksaTv_TextOr(platform, OryksaTv_Platform())}
    if l <> "" then b.locale = l
    if whisper then b.whisper = true
    if not voice then b.voice = false
    if voice and OryksaTv_HasText(cachedRev) then
        b.cached = true
        b.voice_rev = cachedRev.Trim()
    end if
    return b
end function

' S4. The body of `POST /public/sessions`: a session token from the business's PUBLIC chat
' token (no secret key). `platform` and `app_id` only when given.
function OryksaTv_PublicSessionBody(chatToken as string, conversationId as string, customerName as dynamic, platform as dynamic, appId as dynamic) as object
    b = {widget_token: chatToken, conversation_id: conversationId}
    if OryksaTv_HasText(customerName) then b.customer_name = customerName
    if OryksaTv_HasText(platform) then b.platform = platform
    if OryksaTv_HasText(appId) then b.app_id = appId
    return b
end function

' The answer of `POST /public/sessions`: {ok, token, error}. Only a 201 with a `client_token`.
function OryksaTv_PublicSessionResult(status as integer, body as dynamic) as object
    j = body
    if OryksaTv_IsStr(body) then j = OryksaTv_ParseJson(body)
    t = OryksaTv_Get(j, "client_token")
    if status = 201 and OryksaTv_HasText(t) then return {ok: true, token: t, error: invalid}
    e = OryksaTv_Map(OryksaTv_Get(j, "error"))
    err = OryksaTv_Error(status, OryksaTv_TextOr(e["code"], "public_session_failed"), OryksaTv_TextOr(e["message"], "Could not open the chat."))
    return {ok: false, token: "", error: err}
end function

' The body of `POST /client/ai` (an AI task of the app, charged by the ORYKSA interaction cost table). Invalid
' when there are neither instructions nor input.
function OryksaTv_AiBody(instructions as dynamic, input as dynamic, schema as dynamic, platform as dynamic) as dynamic
    b = {platform: OryksaTv_TextOr(platform, OryksaTv_Platform())}
    if OryksaTv_IsStr(instructions) and instructions <> "" then b.instructions = instructions
    if OryksaTv_IsStr(input) and input <> "" then b.input = input
    if not b.DoesExist("instructions") and not b.DoesExist("input") then return invalid
    if OryksaTv_IsAA(schema) then b.schema = schema
    return b
end function

' The answer of `POST /client/ai`: {text, json, interactionsSpent, interactionsRemaining}.
function OryksaTv_ParseAiResult(j as dynamic) as object
    u = OryksaTv_Map(OryksaTv_Get(j, "oryksa"))
    spent = OryksaTv_ToInt(u["interactions_spent"])
    if OryksaTv_IsNone(spent) then spent = 0
    out = {text: OryksaTv_ToStr(OryksaTv_Get(j, "text")), json: invalid, interactionsSpent: spent, interactionsRemaining: OryksaTv_ToInt(u["interactions_remaining"])}
    jj = OryksaTv_Get(j, "json")
    if OryksaTv_IsAA(jj) then out.json = jj
    return out
end function

' The screen the person is on in the app, as the chat takes it: {screen, title, items (<= 20)}.
function OryksaTv_AppContextJson(ctx as dynamic) as dynamic
    if not OryksaTv_IsAA(ctx) then return invalid
    out = {}
    if OryksaTv_IsStr(ctx.screen) then out.screen = ctx.screen
    if OryksaTv_IsStr(ctx.title) then out.title = ctx.title
    items = []
    for each it in OryksaTv_List(ctx.items)
        if items.Count() < 20 then items.Push(OryksaTv_ToStr(it))
    end for
    if items.Count() > 0 then out.items = items
    if out.Count() = 0 then return invalid
    return out
end function

' The body of `POST /client/chat` (the assistant panel).
function OryksaTv_ChatBody(message as string, platform as dynamic, lang as dynamic, voice as boolean, appContext as dynamic) as object
    b = {message: message, platform: OryksaTv_TextOr(platform, OryksaTv_Platform())}
    if OryksaTv_HasText(lang) then b.lang = lang
    ctx = OryksaTv_AppContextJson(appContext)
    if OryksaTv_IsAA(ctx) then b.app_context = ctx
    if voice then b.voice = true
    return b
end function

' The answer of `POST /client/chat`: {status, reply, speech, conversationId}.
function OryksaTv_ParseReply(j as dynamic) as object
    return {status: OryksaTv_TextOr(OryksaTv_Get(j, "status"), "replied"), reply: OryksaTv_ToStr(OryksaTv_Get(j, "reply")), speech: OryksaTv_ToStr(OryksaTv_Get(j, "speech")), conversationId: OryksaTv_ToStr(OryksaTv_Get(j, "conversation_id"))}
end function

' The last message of `GET /client/messages` when it is the AI's: {found, text}.
function OryksaTv_LastAssistantMessage(j as dynamic) as object
    list = OryksaTv_List(OryksaTv_Get(j, "messages"))
    if list.Count() = 0 then return {found: false, text: ""}
    last = OryksaTv_Map(list[list.Count() - 1])
    role = OryksaTv_TextOr(last["role"], "assistant")
    if role <> "assistant" then return {found: false, text: ""}
    return {found: true, text: OryksaTv_ToStr(last["content"])}
end function

' S3. The body of `POST /client/tv/pair`.
function OryksaTv_PairBody(locale as dynamic, platform as dynamic) as object
    b = {platform: OryksaTv_TextOr(platform, OryksaTv_Platform())}
    l = OryksaTv_NormalizeLocale(locale)
    if l <> "" then b.locale = l
    return b
end function

' S2. The path of the TV configuration in [locale].
function OryksaTv_ConfigPath(locale as dynamic) as string
    l = OryksaTv_NormalizeLocale(locale)
    if l = "" then return "/client/agent"
    return "/client/agent?locale=" + OryksaTv_Encode(l)
end function

' How long the events long-poll may wait on the server: at most 30 s (the server maximum), 5 s
' under the request time limit, at least 1 s.
function OryksaTv_ClampWait(waitSec as dynamic, timeoutMs as dynamic) as integer
    w = OryksaTv_ToInt(waitSec)
    if OryksaTv_IsNone(w) then w = 25
    t = OryksaTv_ToInt(timeoutMs)
    if OryksaTv_IsNone(t) then t = 60000
    limit = t \ 1000 - 5
    if w > limit then w = limit
    if w > 30 then w = 30
    if w < 1 then w = 1
    return w
end function

' S3. The path of the events long-poll.
function OryksaTv_EventsPath(pairId as string, after as integer, waitSec as dynamic, timeoutMs as dynamic) as string
    return "/client/tv/pair/" + OryksaTv_Encode(pairId) + "/events?after=" + Str(after).Trim() + "&wait=" + Str(OryksaTv_ClampWait(waitSec, timeoutMs)).Trim()
end function

' S3. The path of one pairing (DELETE ends it).
function OryksaTv_PairPath(pairId as string) as string
    return "/client/tv/pair/" + OryksaTv_Encode(pairId)
end function

' The instructions of sayGenerated: the app's, plus the locale and the length the voice takes.
function OryksaTv_GeneratedInstructions(instructions as dynamic, locale as string, maxChars as integer) as string
    nl = Chr(10)
    return OryksaTv_ToStr(instructions) + nl + nl + "Write the answer in the language of the locale " + locale + ", as plain text to be spoken aloud (no markdown, no lists, no emojis), at most " + Str(maxChars).Trim() + " characters."
end function

' ---------------------------------------------------------------------------------------------
' The presenter's line: what the server answered, and the charging gate
' ---------------------------------------------------------------------------------------------

' What `POST /client/tts` answered, from a response {status, headers, bytes, file, error}:
' {error, speech}. speech: {locale, voiceRev, voiceStatus, spent, remaining, bytes, file,
' hasAudio}, or invalid when the server gave nothing for the line (`voice_unavailable`).
'   200 with MP3 bytes: a new voice.
'   204: no audio (`X-ORYKSA-Voice-Status`: cached, captions or unavailable).
'   402 `interactions_exhausted`, 429, a network error...: error.
function OryksaTv_TtsResult(resp as dynamic, requestedLocale as dynamic) as object
    r = OryksaTv_Map(resp)
    err = r["error"]
    if OryksaTv_IsAA(err) then
        if OryksaTv_ToStr(err.code) = "voice_unavailable" then return {error: invalid, speech: invalid}
        return {error: err, speech: invalid}
    end if
    status = OryksaTv_ToInt(r["status"])
    if OryksaTv_IsNone(status) then status = 0
    if status < 200 or status > 299 then
        return {error: OryksaTv_Error(status, "http_" + Str(status).Trim(), "Request failed with HTTP " + Str(status).Trim()), speech: invalid}
    end if
    h = r["headers"]
    bytes = OryksaTv_ToInt(r["bytes"])
    if OryksaTv_IsNone(bytes) then bytes = 0
    file = OryksaTv_ToStr(r["file"])
    loc = OryksaTv_TextOr(OryksaTv_Header(h, "x-oryksa-locale"), OryksaTv_NormalizeLocale(requestedLocale))
    sp = {locale: loc, voiceRev: OryksaTv_TextOr(OryksaTv_Header(h, "x-oryksa-voice-rev"), ""), voiceStatus: OryksaTv_TextOr(OryksaTv_Header(h, "x-oryksa-voice-status"), ""), spent: OryksaTv_ToInt(OryksaTv_Header(h, "x-oryksa-interactions-spent")), remaining: OryksaTv_ToInt(OryksaTv_Header(h, "x-oryksa-interactions-remaining")), bytes: bytes, file: file, hasAudio: bytes > 0 and file <> "", status: status}
    return {error: invalid, speech: sp}
end function

' The charging gate: a line is shown or played ONLY when the server counted it
' (`X-ORYKSA-Interactions-Spent` >= 1). Otherwise: not shown, error `not_counted`, and she stops
' at that piece. {show, error}.
function OryksaTv_ChargeGate(speech as dynamic) as object
    if OryksaTv_IsAA(speech) then
        spent = speech.spent
        if OryksaTv_IsNum(spent) then
            if spent >= 1 then return {show: true, error: invalid}
        end if
    end if
    return {show: false, error: OryksaTv_Error(0, "not_counted", "The server did not count this line, so it is not shown.")}
end function

' The key of a line kept on the device: voice revision + locale + whisper + text.
function OryksaTv_CacheKey(rev as dynamic, locale as dynamic, whisper as boolean, text as string) as string
    r = "-"
    if OryksaTv_HasText(rev) then r = rev
    w = "0"
    if whisper then w = "1"
    return r + "|" + OryksaTv_ToStr(locale) + "|" + w + "|" + text
end function

' SHA-1 of [s] (UTF-8) in lower-case hex.
function OryksaTv_Sha1Hex(s as string) as string
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(s)
    d = CreateObject("roEVPDigest")
    d.Setup("sha1")
    return LCase(d.Process(ba))
end function

' The file of a kept line under [root] (for example `tmp:/oryksa_tv_voice/`).
function OryksaTv_CacheFileFor(root as string, key as string) as string
    r = root
    if Right(r, 1) <> "/" then r = r + "/"
    return r + OryksaTv_Sha1Hex(key) + ".mp3"
end function

' Says one piece of a presenter line (the Flutter `_speakChunk`, step by step). Returns false
' when the server did not count it (then nothing is shown and she stops) or when she was
' stopped. [env] gives the device side (each member is called as env.member(...)):
'   cfg, platform, revByLocale (an associative array kept between lines)
'   isCurrent() -> false once she was stopped or given another text
'   cacheGet(key) -> file of the kept line or invalid; cachePut(key, file) -> kept file or invalid
'   speak(body) -> the response of POST /client/tts {status, headers, bytes, file, error, cancelled}
'   onSpeech(body, result), onError(error), markConfigStale()
'   show(line), readOnly(lines) (subtitles at reading speed, no sound)
'   play(file, lines) -> {ok, started, error} (the voice, with the subtitles timed on it)
function OryksaTv_SpeakChunk(env as object, chunk as string, whisper as boolean, voice as boolean) as boolean
    cfg = env.cfg
    locale = OryksaTv_ToStr(cfg.locale)
    rev0 = OryksaTv_TextOr(cfg.voiceRev, invalid)
    if OryksaTv_IsNone(rev0) then rev0 = OryksaTv_TextOr(env.revByLocale[locale], invalid)
    file = invalid
    if voice then file = env.cacheGet(OryksaTv_CacheKey(rev0, locale, whisper, chunk))
    kept = OryksaTv_HasText(file)
    if not kept then file = invalid
    cachedRev = invalid
    if kept then cachedRev = rev0
    ' Every piece is asked of the server each time, even one the device already has: each time
    ' she says it, it is charged (owner, 26/11/2026). For a kept line the server only charges it.
    body = OryksaTv_TtsBody(chunk, locale, env.platform, whisper, voice, cachedRev)
    resp = env.speak(body)
    if OryksaTv_IsTrue(OryksaTv_Get(resp, "cancelled")) then return false
    if not env.isCurrent() then return false
    res = OryksaTv_TtsResult(resp, locale)
    env.onSpeech(body, res)
    if OryksaTv_IsAA(res.error) then
        env.onError(res.error)
        return false
    end if
    gate = OryksaTv_ChargeGate(res.speech)
    if not gate.show then
        env.onError(gate.error)
        return false
    end if
    sp = res.speech
    if voice and sp.hasAudio then
        rev = sp.voiceRev
        if rev <> "" then env.revByLocale[locale] = rev
        ' The server speaks with another voice than the configuration says: the business changed
        ' it, so the configuration is read again and the old kept lines stop being used.
        if rev <> "" and OryksaTv_HasText(cfg.voiceRev) and rev <> cfg.voiceRev then env.markConfigStale()
        keyRev = rev
        if keyRev = "" then keyRev = OryksaTv_TextOr(cfg.voiceRev, invalid)
        saved = env.cachePut(OryksaTv_CacheKey(keyRev, locale, whisper, chunk), sp.file)
        if OryksaTv_HasText(saved) then
            file = saved
        else
            file = sp.file
        end if
    end if
    if not env.isCurrent() then return false
    lines = OryksaTv_SubtitleLines(chunk, 90)
    if lines.Count() = 0 then return true
    if OryksaTv_IsNone(file) then
        ' Counted, with no voice (none asked for, or none for this locale): the subtitles only,
        ' at reading speed. Never a robot voice.
        env.readOnly(lines)
        return true
    end if
    p = env.play(file, lines)
    if OryksaTv_IsAA(p) then
        if not OryksaTv_IsTrue(p.ok) then
            if OryksaTv_IsAA(p.error) then env.onError(p.error)
            if not OryksaTv_IsTrue(p.started) and env.isCurrent() then env.readOnly(lines)
        end if
    end if
    return true
end function

' Says [text] piece by piece (pieces of up to `rules.presenterMaxChars`, 600 by default). Each
' piece is charged when she says it; she stops at the first piece the server did not count.
function OryksaTv_PresenterSay(env as object, text as dynamic, whisper as boolean, voice as boolean) as boolean
    t = OryksaTv_CollapseSpaces(text)
    if t = "" then return true
    maxChars = 600
    rules = OryksaTv_Get(env.cfg, "rules")
    if OryksaTv_IsAA(rules) then
        m2 = OryksaTv_ToInt(rules.presenterMaxChars)
        if not OryksaTv_IsNone(m2) then maxChars = m2
    end if
    for each chunk in OryksaTv_SplitForSpeech(t, maxChars)
        if not env.isCurrent() then return false
        if not OryksaTv_SpeakChunk(env, chunk, whisper, voice) then return false
    end for
    return true
end function

' A presenter command from the app: a text, or {text, whisper, voice, instructions, input}.
function OryksaTv_SayParams(params as dynamic) as object
    p = {text: "", whisper: false, voice: true, instructions: "", input: ""}
    if OryksaTv_IsStr(params) then
        p.text = params
        return p
    end if
    if not OryksaTv_IsAA(params) then return p
    p.text = OryksaTv_ToStr(params.text)
    p.whisper = OryksaTv_IsTrue(params.whisper)
    p.voice = not OryksaTv_IsFalse(params.voice)
    p.instructions = OryksaTv_ToStr(params.instructions)
    p.input = OryksaTv_ToStr(params.input)
    return p
end function

' ---------------------------------------------------------------------------------------------
' S2. The TV configuration (`GET /client/agent?locale=`, block `tv`)
' ---------------------------------------------------------------------------------------------

' Short English texts used only when the server sends no text for a key (older servers).
function OryksaTv_FallbackTexts() as object
    return {
        assistant_title: "Ask the AI"
        assistant_hint: "Pick a question or talk on your phone"
        you: "You"
        thinking: "Thinking…"
        pair_title: "Talk on your phone"
        pair_step_scan: "Point your phone camera at the code"
        pair_step_code: "Or open {url} and type {code}"
        pair_waiting: "Waiting for the phone…"
        pair_connected: "Phone connected"
        pair_expired: "The code expired"
        listening: "Listening…"
        phone_left: "The phone disconnected"
        open_on_phone: "Open on your phone"
        retry: "Try again"
        close: "Close"
        error: "Something went wrong. Try again."
        type_message: "Type a message"
        send: "Send"
    }
end function

' `tv.rules`: {phoneVoice, tvMic, speakReplies, presenterMaxChars}.
function OryksaTv_ParseRules(j as dynamic) as object
    r = OryksaTv_Map(j)
    maxChars = OryksaTv_ToInt(r["presenter_max_chars"])
    if OryksaTv_IsNone(maxChars) then
        maxChars = 600
    else if maxChars < 40 then
        maxChars = 600
    end if
    tvMic = "auto"
    if OryksaTv_ToStr(r["tv_mic"]) = "off" then tvMic = "off"
    return {phoneVoice: not OryksaTv_IsFalse(r["phone_voice"]), tvMic: tvMic, speakReplies: not OryksaTv_IsFalse(r["speak_replies"]), presenterMaxChars: maxChars}
end function

' One entry of `tv.actions`: {id, kind, label, message}, or invalid when the kind is unknown,
' the label is empty, or a `message` button has no message.
function OryksaTv_ParseAction(j as dynamic) as dynamic
    if not OryksaTv_IsAA(j) then return invalid
    label = OryksaTv_ToStr(j["label"]).Trim()
    if label = "" then return invalid
    kind = OryksaTv_ToStr(j["kind"])
    if kind <> "message" and kind <> "phone_voice" and kind <> "close" then return invalid
    message = OryksaTv_ToStr(j["message"]).Trim()
    if kind = "message" and message = "" then return invalid
    id = OryksaTv_ToStr(j["id"])
    if id = "" then id = label
    return {id: id, kind: kind, label: label, message: message}
end function

' The configuration from the answer of `GET /client/agent?locale=...`. Without a `tv` block
' (older servers) fromServer is false and the texts are the English fallback.
' {locale, voiceRev, presenterName, presenterAvatar, texts, suggestions, actions, rules, fromServer}
function OryksaTv_ParseConfig(j as dynamic, requestedLocale as dynamic) as object
    root = OryksaTv_Map(j)
    tvBlock = root["tv"]
    fromServer = OryksaTv_IsAA(tvBlock)
    t = OryksaTv_Map(tvBlock)
    presenter = OryksaTv_Map(t["presenter"])
    texts = {}
    tx = OryksaTv_Map(t["texts"])
    for each k in tx
        texts[LCase(k)] = OryksaTv_ToStr(tx[k])
    end for
    sugg = []
    for each s in OryksaTv_List(t["suggestions"])
        v = OryksaTv_ToStr(s).Trim()
        if v <> "" then sugg.Push(v)
    end for
    actions = []
    for each a in OryksaTv_List(t["actions"])
        act = OryksaTv_ParseAction(a)
        if OryksaTv_IsAA(act) then actions.Push(act)
    end for
    if not fromServer then print "ORYKSA TV: the server sent no ""tv"" block in /client/agent; using the English fallback."
    name = OryksaTv_TextOr(presenter["name"], OryksaTv_TextOr(root["name"], "ORYKSA"))
    avatar = OryksaTv_TextOr(presenter["avatar"], OryksaTv_TextOr(root["avatar"], OryksaTv_DefaultAvatar()))
    return {locale: OryksaTv_TextOr(t["locale"], OryksaTv_NormalizeLocale(requestedLocale)), voiceRev: OryksaTv_TextOr(t["voice_rev"], ""), presenterName: name, presenterAvatar: avatar, texts: texts, suggestions: sugg, actions: actions, rules: OryksaTv_ParseRules(t["rules"]), fromServer: fromServer}
end function

' The configuration used when the server cannot be reached: the English fallback texts (the
' pieces keep working, without the server's texts).
function OryksaTv_FallbackConfig(locale as dynamic) as object
    return {locale: OryksaTv_NormalizeLocale(locale), voiceRev: "", presenterName: "ORYKSA", presenterAvatar: OryksaTv_DefaultAvatar(), texts: {}, suggestions: [], actions: [], rules: OryksaTv_ParseRules({}), fromServer: false}
end function

' The text for [key] in [cfg] (the server's, already in the chosen language), with `{name}`
' replaced by [vars]. A missing key uses the short English fallback.
function OryksaTv_Text(cfg as dynamic, key as string, vars as dynamic) as string
    s = OryksaTv_Get(OryksaTv_Get(cfg, "texts"), key)
    if not OryksaTv_HasText(s) then
        fb = OryksaTv_FallbackTexts()
        if fb.DoesExist(key) then
            s = fb[key]
        else
            s = key
        end if
    end if
    if OryksaTv_IsAA(vars) then
        for each k in vars
            s = s.Replace("{" + k + "}", OryksaTv_ToStr(vars[k]))
        end for
    end if
    return s
end function

' The buttons of the assistant panel, in order: the suggested questions, the server's buttons
' (the phone one only when `rules.phoneVoice`), typing, closing. Each: {label, kind, message}.
' kind: "message" (send message), "phone_voice", "close", "type".
function OryksaTv_AssistantButtons(cfg as dynamic) as object
    out = []
    for each s in OryksaTv_List(OryksaTv_Get(cfg, "suggestions"))
        out.Push({label: s, kind: "message", message: s})
    end for
    rules = OryksaTv_Map(OryksaTv_Get(cfg, "rules"))
    phoneOk = not OryksaTv_IsFalse(rules["phoneVoice"])
    for each a in OryksaTv_List(OryksaTv_Get(cfg, "actions"))
        if OryksaTv_IsAA(a) then
            if a.kind <> "phone_voice" or phoneOk then
                msg = OryksaTv_ToStr(a.message)
                if msg = "" then msg = a.label
                out.Push({label: a.label, kind: a.kind, message: msg})
            end if
        end if
    end for
    out.Push({label: OryksaTv_Text(cfg, "type_message", invalid), kind: "type", message: ""})
    out.Push({label: OryksaTv_Text(cfg, "close", invalid), kind: "close", message: ""})
    return out
end function

' ---------------------------------------------------------------------------------------------
' S3. The phone as the microphone
' ---------------------------------------------------------------------------------------------

' The answer of `POST /client/tv/pair`: {ok, pairing, error}. pairing: {pairId, code, url,
' shortUrl, qrPngUrl, expiresIn, createdAtSec, expiresAtSec}.
function OryksaTv_ParsePairing(j as dynamic, nowSec as integer) as object
    id = OryksaTv_ToStr(OryksaTv_Get(j, "pair_id"))
    code = OryksaTv_ToStr(OryksaTv_Get(j, "code"))
    if id = "" or code = "" then return {ok: false, pairing: invalid, error: OryksaTv_Error(0, "bad_pairing", "The pairing has no pair_id or code.")}
    url = OryksaTv_ToStr(OryksaTv_Get(j, "url"))
    shortUrl = OryksaTv_ToStr(OryksaTv_Get(j, "short_url"))
    if shortUrl = "" then shortUrl = url
    exp = OryksaTv_ToInt(OryksaTv_Get(j, "expires_in"))
    if OryksaTv_IsNone(exp) then exp = 300
    p = {pairId: id, code: code, url: url, shortUrl: shortUrl, qrPngUrl: OryksaTv_ToStr(OryksaTv_Get(j, "qr_png_url")), expiresIn: exp, createdAtSec: nowSec, expiresAtSec: nowSec + exp}
    return {ok: true, pairing: p, error: invalid}
end function

' One phone event: {seq, kind, text, lang, isFinal}. kind: paired, listening, stopped, text,
' phone_left, expired, closed, or unknown (newer servers: ignored).
function OryksaTv_ParseEvent(j as dynamic) as object
    e = OryksaTv_Map(j)
    seq = OryksaTv_ToInt(e["seq"])
    if OryksaTv_IsNone(seq) then seq = 0
    kind = OryksaTv_ToStr(e["type"])
    known = {paired: 1, listening: 1, stopped: 1, text: 1, phone_left: 1, expired: 1, closed: 1}
    if kind = "" or not known.DoesExist(kind) then kind = "unknown"
    return {seq: seq, kind: kind, text: OryksaTv_ToStr(e["text"]), lang: OryksaTv_ToStr(e["lang"]), isFinal: not OryksaTv_IsFalse(e["final"])}
end function

' One answer of the events long-poll: {state, nextSeq, events, phoneConnected}. nextSeq follows
' the highest seq; an empty answer keeps [after]. phoneConnected: true, false or invalid.
function OryksaTv_ParseEventsPage(j as dynamic, after as integer) as object
    root = OryksaTv_Map(j)
    events = []
    for each it in OryksaTv_List(root["events"])
        if OryksaTv_IsAA(it) then events.Push(OryksaTv_ParseEvent(it))
    end for
    nextSeq = OryksaTv_ToInt(root["next"])
    if OryksaTv_IsNone(nextSeq) then nextSeq = after
    for each e in events
        if e.seq > nextSeq then nextSeq = e.seq
    end for
    phone = invalid
    if OryksaTv_IsBool(root["phone"]) then phone = root["phone"]
    return {state: OryksaTv_TextOr(root["state"], "waiting"), nextSeq: nextSeq, events: events, phoneConnected: phone}
end function

' True from start until stop (or the code expired, or the pairing ended).
function OryksaTv_PhoneIsActive(state as dynamic) as boolean
    s = OryksaTv_ToStr(state)
    return s = "creating" or s = "waiting" or s = "paired" or s = "listening" or s = "phone_left"
end function

' What one phone event does: {state, text, ended}. text: the final text the person said
' ("" for the other events). ended: the pairing is over (expired or closed).
function OryksaTv_PhoneOnEvent(state as dynamic, ev as object) as object
    s = OryksaTv_ToStr(state)
    k = ev.kind
    if k = "paired" then return {state: "paired", text: "", ended: false}
    if k = "listening" then return {state: "listening", text: "", ended: false}
    if k = "stopped" then return {state: "paired", text: "", ended: false}
    if k = "text" then
        t = OryksaTv_ToStr(ev.text).Trim()
        if not OryksaTv_IsTrue(ev.isFinal) then t = ""
        return {state: "paired", text: t, ended: false}
    end if
    if k = "phone_left" then return {state: "phone_left", text: "", ended: false}
    if k = "expired" then return {state: "expired", text: "", ended: true}
    if k = "closed" then return {state: "closed", text: "", ended: true}
    return {state: s, text: "", ended: false}
end function

' After a failed events request: "expired" (410 or pair_expired), "closed" (404 or
' pair_not_found), or "retry" (network and other errors: ask again after a pause).
function OryksaTv_PhonePollError(err as dynamic) as string
    e = OryksaTv_Map(err)
    code = OryksaTv_ToStr(e["code"])
    status = OryksaTv_ToInt(e["status"])
    if OryksaTv_IsNone(status) then status = 0
    if code = "pair_expired" or status = 410 then return "expired"
    if code = "pair_not_found" or status = 404 then return "closed"
    return "retry"
end function

' The state of a page that ends the pairing ("expired" or "closed"), or "".
function OryksaTv_PhonePageEnd(pageState as dynamic) as string
    s = OryksaTv_ToStr(pageState)
    if s = "expired" or s = "closed" then return s
    return ""
end function

' The text key of the pairing card's status line for [state].
function OryksaTv_PairStatusKey(state as dynamic) as string
    s = OryksaTv_ToStr(state)
    if s = "paired" then return "pair_connected"
    if s = "listening" then return "listening"
    if s = "phone_left" then return "phone_left"
    if s = "expired" then return "pair_expired"
    if s = "closed" or s = "error" then return "error"
    return "pair_waiting"
end function

' True when the pairing card shows the retry button (the pairing is over or the phone left).
function OryksaTv_PairEnded(state as dynamic) as boolean
    s = OryksaTv_ToStr(state)
    return s = "expired" or s = "closed" or s = "error" or s = "phone_left"
end function

' True when the pairing card shows the QR and the code.
function OryksaTv_PairShowsQr(state as dynamic, pairing as dynamic) as boolean
    if not OryksaTv_IsAA(pairing) then return false
    if not OryksaTv_HasText(pairing.code) then return false
    s = OryksaTv_ToStr(state)
    if OryksaTv_PairEnded(s) then return false
    return s <> "paired" and s <> "listening"
end function

' The text key of the phone line of the assistant panel while the QR card is closed, or "".
function OryksaTv_PanelPhoneStatusKey(state as dynamic) as string
    s = OryksaTv_ToStr(state)
    if s = "paired" then return "pair_connected"
    if s = "listening" then return "listening"
    if s = "phone_left" then return "phone_left"
    return ""
end function

' The code with spaces between the letters, so it reads well from the sofa.
function OryksaTv_SpacedCode(code as dynamic) as string
    c = OryksaTv_ToStr(code)
    out = ""
    for i = 1 to Len(c)
        if i > 1 then out = out + " "
        out = out + Mid(c, i, 1)
    end for
    return out
end function
