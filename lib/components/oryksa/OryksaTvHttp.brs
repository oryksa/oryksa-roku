' ORYKSA TV SDK for Roku: HTTPS and files, for Task nodes ONLY (roUrlTransfer cannot run on the
' render thread).
'
' Every wait here goes through [hooks] {port, onMessage(msg), onTick()}: the Task's message port,
' and two functions that return true to stop waiting (for example when the app gave the presenter
' another text). They are called as hooks.onMessage(...), so inside them `m` is the hooks object:
' they reach the Task with GetGlobalAA().
'
' A response is always {status, headers (lower-case names), text, json, bytes, file, error,
' cancelled}. error is an ORYKSA error {status, code, message, details} or invalid.

function OryksaTvHttp_NowSec() as integer
    return CreateObject("roDateTime").AsSeconds()
end function

function OryksaTvHttp_Empty(status as integer, err as dynamic, cancelled as boolean) as object
    return {status: status, headers: {}, text: "", json: invalid, bytes: 0, file: "", error: err, cancelled: cancelled}
end function

' Waits [ms] while still listening to the Task. True when a hook asked to stop.
function OryksaTvHttp_Sleep(ms as integer, hooks as object) as boolean
    t = CreateObject("roTimespan")
    while t.TotalMilliseconds() < ms
        left = ms - t.TotalMilliseconds()
        if left > 100 then left = 100
        if left < 1 then left = 1
        msg = wait(left, hooks.port)
        if msg <> invalid then
            if hooks.onMessage(msg) then return true
        end if
        if hooks.onTick() then return true
    end while
    return false
end function

' The size of a file in bytes (0 when it is not there).
function OryksaTvHttp_FileSize(path as string) as integer
    if path = "" then return 0
    fs = CreateObject("roFileSystem")
    if not fs.Exists(path) then return 0
    st = fs.Stat(path)
    if OryksaTv_IsAA(st) then
        s = OryksaTv_ToInt(st.size)
        if not OryksaTv_IsNone(s) then return s
    end if
    return 0
end function

' Writes [text] to [path] as UTF-8.
function OryksaTvHttp_WriteText(path as string, text as string) as boolean
    ba = CreateObject("roByteArray")
    ba.FromAsciiString(text)
    return ba.WriteFile(path)
end function

' One request to the ORYKSA API, with the session token (renewed once when it expired). In the
' simulation (tv.simulated) the simulated server answers and nothing leaves the device.
' [req]: {method, path, body (associative array or invalid), toFile ("" or a tmp:/ path for a
' binary answer), auth (false: no token)}.
function OryksaTvHttp_Send(tv as object, req as object, hooks as object) as object
    if tv.simulated then return OryksaTvHttp_Fake(tv, req, hooks)
    useAuth = not OryksaTv_IsFalse(req.auth)
    token = ""
    if useAuth then
        tk = OryksaTvHttp_Token(tv, false, hooks)
        if tk.cancelled then return OryksaTvHttp_Empty(0, invalid, true)
        if OryksaTv_IsAA(tk.error) then return OryksaTvHttp_Empty(tk.error.status, tk.error, false)
        token = tk.token
    end if
    r = OryksaTvHttp_Raw(tv, req, token, hooks)
    if useAuth and not r.cancelled and OryksaTv_ShouldRefreshToken(r.error) then
        tk = OryksaTvHttp_Token(tv, true, hooks)
        if tk.cancelled then return OryksaTvHttp_Empty(0, invalid, true)
        if not OryksaTv_IsAA(tk.error) then r = OryksaTvHttp_Raw(tv, req, tk.token, hooks)
    end if
    return r
end function

' A JSON request: {ok, json (an associative array, {} when the body was empty), status, error,
' cancelled}.
function OryksaTvHttp_Json(tv as object, method as string, path as string, body as dynamic, hooks as object) as object
    r = OryksaTvHttp_Send(tv, {method: method, path: path, body: body, toFile: ""}, hooks)
    if r.cancelled then return {ok: false, json: {}, status: 0, error: invalid, cancelled: true}
    if OryksaTv_IsAA(r.error) then return {ok: false, json: {}, status: r.status, error: r.error, cancelled: false}
    j = r.json
    if not OryksaTv_IsAA(j) then j = {}
    return {ok: true, json: j, status: r.status, error: invalid, cancelled: false}
end function

' The session token: tv.clientToken; otherwise (or [force]d after a 401) a new one. With
' tv.chatToken (an app without a server of its own) it opens a public session; with a token from
' the app's server it sets tv.tokenNeeded and waits up to tv.tokenWaitMs for a new
' tv.clientToken. The token is never printed.
function OryksaTvHttp_Token(tv as object, force as boolean, hooks as object) as object
    t = tv.clientToken
    if not force and OryksaTv_HasText(t) then return {token: t, error: invalid, cancelled: false}
    chat = tv.chatToken
    if OryksaTv_HasText(chat) then
        conv = tv.conversationId
        if not OryksaTv_HasText(conv) then
            conv = OryksaTv_RandomHex(24)
            tv.conversationId = conv
        end if
        body = OryksaTv_PublicSessionBody(chat, conv, tv.customerName, tv.platform, tv.appId)
        r = OryksaTvHttp_Raw(tv, {method: "POST", path: "/public/sessions", body: body, toFile: ""}, "", hooks)
        if r.cancelled then return {token: "", error: invalid, cancelled: true}
        s = OryksaTv_PublicSessionResult(r.status, r.text)
        if s.ok then
            tv.clientToken = s.token
            return {token: s.token, error: invalid, cancelled: false}
        end if
        return {token: "", error: s.error, cancelled: false}
    end if
    before = OryksaTv_ToStr(t)
    tv.tokenNeeded = true
    limit = OryksaTv_ToInt(tv.tokenWaitMs)
    if OryksaTv_IsNone(limit) then limit = 15000
    waited = CreateObject("roTimespan")
    while waited.TotalMilliseconds() < limit
        if OryksaTvHttp_Sleep(250, hooks) then return {token: "", error: invalid, cancelled: true}
        now = tv.clientToken
        if OryksaTv_HasText(now) and now <> before then return {token: now, error: invalid, cancelled: false}
    end while
    return {token: "", error: OryksaTv_Error(401, "no_token", "No session token."), cancelled: false}
end function

' The request itself, with roUrlTransfer (HTTPS with the Roku's certificates). Headers are read
' with GetResponseHeadersArray, which works for any status (GetResponseHeaders only for 2xx).
function OryksaTvHttp_Raw(tv as object, req as object, token as string, hooks as object) as object
    method = UCase(OryksaTv_TextOr(req.method, "GET"))
    toFile = OryksaTv_ToStr(req.toFile)
    reqFile = ""
    xfer = CreateObject("roUrlTransfer")
    xfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    xfer.InitClientCertificates()
    xfer.SetMessagePort(hooks.port)
    xfer.SetUrl(OryksaTv_JoinUrl(tv.baseUrl, req.path))
    xfer.RetainBodyOnError(true)
    xfer.EnableEncodings(true)
    xfer.AddHeader("X-ORYKSA-SDK", OryksaTv_SdkHeader())
    xfer.AddHeader("Accept", "application/json")
    if token <> "" then xfer.AddHeader("Authorization", "Bearer " + token)
    started = false
    if method = "GET" then
        started = xfer.AsyncGetToString()
    else if method = "DELETE" then
        xfer.SetRequest("DELETE")
        started = xfer.AsyncGetToString()
    else
        xfer.AddHeader("Content-Type", "application/json")
        body = req.body
        if not OryksaTv_IsAA(body) then body = {}
        json = FormatJson(body)
        if toFile <> "" then
            ' A binary answer (the presenter's MP3) goes straight to a file.
            reqFile = toFile + ".req.json"
            OryksaTvHttp_WriteText(reqFile, json)
            xfer.SetRequest(method)
            started = xfer.AsyncPostFromFileToFile(reqFile, toFile)
        else
            xfer.SetRequest(method)
            started = xfer.AsyncPostFromString(json)
        end if
    end if
    if not started then
        if reqFile <> "" then DeleteFile(reqFile)
        return OryksaTvHttp_Empty(0, OryksaTv_Error(0, "network_error", "Could not start the request."), false)
    end if
    limitMs = OryksaTv_ToInt(tv.timeoutMs)
    if OryksaTv_IsNone(limitMs) then limitMs = 60000
    clock = CreateObject("roTimespan")
    while true
        msg = wait(100, hooks.port)
        if type(msg) = "roUrlEvent" then
            if msg.GetSourceIdentity() = xfer.GetIdentity() and msg.GetInt() = 1 then
                return OryksaTvHttp_Finish(msg, toFile, reqFile)
            end if
        else if msg <> invalid then
            if hooks.onMessage(msg) then
                xfer.AsyncCancel()
                OryksaTvHttp_Clean(toFile, reqFile)
                return OryksaTvHttp_Empty(0, invalid, true)
            end if
        end if
        if hooks.onTick() then
            xfer.AsyncCancel()
            OryksaTvHttp_Clean(toFile, reqFile)
            return OryksaTvHttp_Empty(0, invalid, true)
        end if
        if clock.TotalMilliseconds() > limitMs then
            xfer.AsyncCancel()
            OryksaTvHttp_Clean(toFile, reqFile)
            return OryksaTvHttp_Empty(0, OryksaTv_Error(0, "timeout", "The request took too long."), false)
        end if
    end while
    return OryksaTvHttp_Empty(0, invalid, true)
end function

sub OryksaTvHttp_Clean(toFile as string, reqFile as string)
    if reqFile <> "" then DeleteFile(reqFile)
    if toFile <> "" then DeleteFile(toFile)
end sub

function OryksaTvHttp_Finish(msg as object, toFile as string, reqFile as string) as object
    status = msg.GetResponseCode()
    headers = OryksaTv_HeadersFromArray(msg.GetResponseHeadersArray())
    text = msg.GetString()
    if reqFile <> "" then DeleteFile(reqFile)
    bytes = 0
    if toFile <> "" then bytes = OryksaTvHttp_FileSize(toFile)
    if status <= 0 then
        OryksaTvHttp_Clean(toFile, "")
        return OryksaTvHttp_Empty(0, OryksaTv_Error(0, "network_error", "Could not reach ORYKSA: " + msg.GetFailureReason()), false)
    end if
    if status >= 400 then
        if toFile <> "" and bytes > 0 and bytes < 65536 then text = ReadAsciiFile(toFile)
        OryksaTvHttp_Clean(toFile, "")
        r = OryksaTvHttp_Empty(status, OryksaTv_ErrorFromBody(status, text), false)
        r.headers = headers
        r.text = text
        return r
    end if
    file = ""
    if toFile <> "" then
        if bytes > 0 then
            file = toFile
        else
            DeleteFile(toFile)
        end if
    end if
    json = invalid
    if toFile = "" then json = OryksaTv_ParseJson(text)
    return {status: status, headers: headers, text: text, json: json, bytes: bytes, file: file, error: invalid, cancelled: false}
end function

' The simulated server (tv.simulated). Its state lives in tv.simState. The long-poll waits on
' the device like the real one, up to the wait asked.
function OryksaTvHttp_Fake(tv as object, req as object, hooks as object) as object
    method = UCase(OryksaTv_ToStr(req.method))
    path = OryksaTv_ToStr(req.path)
    writes = method = "DELETE" or (method = "POST" and (path = "/client/tv/pair" or path = "/public/sessions"))
    waitMs = 0
    q = Instr(1, path, "?")
    if method = "GET" and Instr(1, path, "/events?") > 0 and q > 0 then
        waitMs = OryksaTv_ClampWait(OryksaTvFake_Query(Mid(path, q + 1))["wait"], tv.timeoutMs) * 1000
    end if
    clock = CreateObject("roTimespan")
    while true
        state = tv.simState
        if not OryksaTv_IsAA(state) then state = OryksaTvFake_NewState()
        if not state.DoesExist("events") then state = OryksaTvFake_NewState()
        r = OryksaTvFake_Handle(state, req)
        if writes then tv.simState = state
        if not r.simWait then return r
        if clock.TotalMilliseconds() >= waitMs then return r
        if OryksaTvHttp_Sleep(250, hooks) then return OryksaTvHttp_Empty(0, invalid, true)
    end while
    return OryksaTvHttp_Empty(0, invalid, true)
end function

' S2. The TV configuration for tv.locale, kept 10 minutes (tv.configTtlSec) unless [refresh].
' {config, error, cancelled}. A new configuration is written to tv.config (with tv.configLocale
' and tv.configAtSec), where every piece reads it.
function OryksaTvHttp_Config(tv as object, refresh as boolean, hooks as object) as object
    l = OryksaTv_NormalizeLocale(tv.locale)
    now = OryksaTvHttp_NowSec()
    c = tv.config
    ttl = OryksaTv_ToInt(tv.configTtlSec)
    if OryksaTv_IsNone(ttl) then ttl = 600
    at = OryksaTv_ToInt(tv.configAtSec)
    if OryksaTv_IsNone(at) then at = 0
    if not refresh and OryksaTv_IsAA(c) and at > 0 and OryksaTv_ToStr(tv.configLocale) = l and now - at < ttl then
        if c.DoesExist("locale") then return {config: c, error: invalid, cancelled: false}
    end if
    r = OryksaTvHttp_Json(tv, "GET", OryksaTv_ConfigPath(l), invalid, hooks)
    if r.cancelled then return {config: invalid, error: invalid, cancelled: true}
    if not r.ok then return {config: invalid, error: r.error, cancelled: false}
    cfg = OryksaTv_ParseConfig(r.json, l)
    if OryksaTv_NormalizeLocale(tv.locale) = l then
        tv.configLocale = l
        tv.configAtSec = now
        tv.config = cfg
    end if
    return {config: cfg, error: invalid, cancelled: false}
end function

' Like OryksaTvHttp_Config, but when the server cannot be reached: the English fallback (the
' pieces keep working without the server's texts). Invalid only when a hook stopped it.
function OryksaTvHttp_ConfigOrFallback(tv as object, hooks as object) as dynamic
    r = OryksaTvHttp_Config(tv, false, hooks)
    if OryksaTv_IsAA(r.config) then return r.config
    if r.cancelled then return invalid
    code = "unknown"
    if OryksaTv_IsAA(r.error) then code = r.error.code
    print "ORYKSA TV: could not read the configuration (" + code + "); using the fallback."
    return OryksaTv_FallbackConfig(tv.locale)
end function

' Makes sure the folder exists (tmp:/oryksa_tv_voice, for example).
sub OryksaTvHttp_EnsureDir(dir as string)
    d = dir
    if Right(d, 1) = "/" then d = Left(d, Len(d) - 1)
    fs = CreateObject("roFileSystem")
    if not fs.Exists(d) then CreateDirectory(d)
end sub

' Keeps at most [maxFiles] kept lines in [dir]; the oldest go first.
sub OryksaTvHttp_Prune(dir as string, maxFiles as integer)
    d = dir
    if Right(d, 1) <> "/" then d = d + "/"
    fs = CreateObject("roFileSystem")
    names = []
    for each n in ListDir(d)
        if Right(n, 4) = ".mp3" and Left(n, 3) <> "dl_" then names.Push(n)
    end for
    extra = names.Count() - maxFiles
    while extra > 0
        oldest = -1
        oldestAt = 0
        for i = 0 to names.Count() - 1
            st = fs.Stat(d + names[i])
            at = 0
            if OryksaTv_IsAA(st) then
                if type(st.mtime) = "roDateTime" then at = st.mtime.AsSeconds()
            end if
            if oldest < 0 or at < oldestAt then
                oldest = i
                oldestAt = at
            end if
        end for
        if oldest < 0 then return
        DeleteFile(d + names[oldest])
        names.Delete(oldest)
        extra = extra - 1
    end while
end sub
