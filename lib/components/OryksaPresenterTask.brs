' ORYKSA TV SDK: the presenter's work on a Task thread (OryksaPresenter creates it).
'
' It waits for commands (say, sayGenerated, stop) and runs the same steps as the Flutter SDK
' (OryksaTv_PresenterSay in OryksaTvLogic.brs): for each piece of up to 600 characters it asks
' POST /client/tts EVERY time, and the piece is shown or played only when the server counted it.
' A new command ends the current one at once (the request is cancelled, the voice stops).

sub init()
    m.top.functionName = "OryksaPresenterTask_Main"
end sub

sub OryksaPresenterTask_Main()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("command", m.port)
    m.audio = m.top.audio
    if m.audio <> invalid then m.audio.observeField("state", m.port)
    m.turn = 0
    m.pending = invalid
    m.busy = false
    m.sayId = ""
    m.revByLocale = {}
    m.dl = 0
    m.cacheRoot = "tmp:/oryksa_tv_voice/"
    tv = m.top.tv
    if tv <> invalid then
        if OryksaTv_HasText(tv.cacheRoot) then m.cacheRoot = tv.cacheRoot
    end if
    if Right(m.cacheRoot, 1) <> "/" then m.cacheRoot = m.cacheRoot + "/"
    OryksaTvHttp_EnsureDir(m.cacheRoot)
    m.hooks = {port: m.port, onMessage: OryksaPresenterTask_HookMessage, onTick: OryksaPresenterTask_HookTick}
    m.lastCmdId = ""
    ' A command set before this thread started observing is still in the field.
    OryksaPresenterTask_TakeCommand(m.top.command)
    while true
        if not OryksaTv_IsAA(m.pending) then
            msg = wait(0, m.port)
            OryksaPresenterTask_Take(msg)
        end if
        if OryksaTv_IsAA(m.pending) then
            cmd = m.pending
            m.pending = invalid
            OryksaPresenterTask_Exec(cmd)
        end if
    end while
end sub

' A command from the app ends the current turn: she stops, or says the new text.
function OryksaPresenterTask_Take(msg as dynamic) as boolean
    if type(msg) <> "roSGNodeEvent" then return false
    if msg.getField() <> "command" then return false
    return OryksaPresenterTask_TakeCommand(msg.getData())
end function

' Each command once (by its id), even when it was both in the field at the start and observed.
function OryksaPresenterTask_TakeCommand(d as dynamic) as boolean
    g = GetGlobalAA()
    if not OryksaTv_IsAA(d) then return false
    if not d.DoesExist("op") then return false
    id = OryksaTv_ToStr(d.id)
    if id <> "" and id = g.lastCmdId then return false
    g.lastCmdId = id
    g.pending = d
    g.turn = g.turn + 1
    return true
end function

function OryksaPresenterTask_HookMessage(msg as dynamic) as boolean
    return OryksaPresenterTask_Take(msg)
end function

function OryksaPresenterTask_HookTick() as boolean
    return false
end function

sub OryksaPresenterTask_Exec(cmd as object)
    op = OryksaTv_ToStr(cmd.op)
    if op = "say" then
        p = OryksaTv_SayParams(cmd)
        OryksaPresenterTask_Say(p.text, p.whisper, p.voice, OryksaTv_ToStr(cmd.id))
    else if op = "sayGenerated" then
        OryksaPresenterTask_SayGenerated(cmd)
    else
        OryksaPresenterTask_Halt()
        if m.busy then OryksaPresenterTask_ToIdle()
    end if
end sub

sub OryksaPresenterTask_Halt()
    if m.audio <> invalid then m.audio.control = "stop"
end sub

sub OryksaPresenterTask_ToIdle()
    m.busy = false
    m.top.phase = "idle"
    m.top.line = ""
    m.top.text = ""
    m.top.ended = true
end sub

sub OryksaPresenterTask_Say(text as string, whisper as boolean, voice as boolean, id as string)
    my = m.turn
    OryksaPresenterTask_Halt()
    t = OryksaTv_CollapseSpaces(text)
    if t = "" then
        if m.busy then OryksaPresenterTask_ToIdle()
        return
    end if
    wasIdle = not m.busy
    m.busy = true
    m.sayId = id
    m.top.text = t
    m.top.line = ""
    m.top.phase = "preparing"
    if wasIdle then m.top.started = true
    cfg = OryksaTvHttp_ConfigOrFallback(m.top.tv, m.hooks)
    if my = m.turn and OryksaTv_IsAA(cfg) then
        env = OryksaPresenterTask_Env(my, cfg)
        OryksaTv_PresenterSay(env, t, whisper, voice)
    end if
    if my = m.turn then OryksaPresenterTask_ToIdle()
end sub

' The AI writes the line (POST /client/ai, charged by the ORYKSA interaction cost table), then she says it
' (each piece charged as in say).
sub OryksaPresenterTask_SayGenerated(cmd as object)
    my = m.turn
    p = OryksaTv_SayParams(cmd)
    id = OryksaTv_ToStr(cmd.id)
    tv = m.top.tv
    cfg = OryksaTvHttp_ConfigOrFallback(tv, m.hooks)
    if my <> m.turn or not OryksaTv_IsAA(cfg) then return
    body = OryksaTv_AiBody(OryksaTv_GeneratedInstructions(p.instructions, cfg.locale, cfg.rules.presenterMaxChars), p.input, invalid, tv.platform)
    r = OryksaTvHttp_Json(tv, "POST", "/client/ai", body, m.hooks)
    if my <> m.turn or r.cancelled then return
    if not r.ok then
        e = r.error
        e.sayId = id
        m.top.error = e
        m.top.generated = {id: id, ok: false, text: "", code: e.code}
        return
    end if
    res = OryksaTv_ParseAiResult(r.json)
    text = res.text.Trim()
    m.top.generated = {id: id, ok: true, text: text, interactionsSpent: res.interactionsSpent}
    if text <> "" then OryksaPresenterTask_Say(text, p.whisper, p.voice, id)
end sub

' The device side of OryksaTv_SpeakChunk. Its functions are called as env.member(...), so `m`
' inside them is env; the Task is GetGlobalAA().
function OryksaPresenterTask_Env(my as integer, cfg as object) as object
    tv = m.top.tv
    return {
        my: my
        cfg: cfg
        platform: OryksaTv_TextOr(tv.platform, OryksaTv_Platform())
        revByLocale: m.revByLocale
        isCurrent: OryksaPresenterTask_EnvIsCurrent
        cacheGet: OryksaPresenterTask_EnvCacheGet
        cachePut: OryksaPresenterTask_EnvCachePut
        speak: OryksaPresenterTask_EnvSpeak
        onSpeech: OryksaPresenterTask_EnvOnSpeech
        onError: OryksaPresenterTask_EnvOnError
        markConfigStale: OryksaPresenterTask_EnvMarkStale
        show: OryksaPresenterTask_EnvShow
        readOnly: OryksaPresenterTask_EnvReadOnly
        play: OryksaPresenterTask_EnvPlay
    }
end function

function OryksaPresenterTask_EnvIsCurrent() as boolean
    return m.my = GetGlobalAA().turn
end function

function OryksaPresenterTask_EnvCacheGet(key as string) as dynamic
    g = GetGlobalAA()
    path = OryksaTv_CacheFileFor(g.cacheRoot, key)
    if OryksaTvHttp_FileSize(path) > 0 then return path
    return invalid
end function

function OryksaPresenterTask_EnvCachePut(key as string, src as string) as dynamic
    g = GetGlobalAA()
    dst = OryksaTv_CacheFileFor(g.cacheRoot, key)
    if src = dst then return dst
    DeleteFile(dst)
    if MoveFile(src, dst) then
        OryksaTvHttp_Prune(g.cacheRoot, 300)
        return dst
    end if
    if CopyFile(src, dst) then
        DeleteFile(src)
        OryksaTvHttp_Prune(g.cacheRoot, 300)
        return dst
    end if
    return invalid
end function

' POST /client/tts; a new voice is written to a tmp:/ file.
function OryksaPresenterTask_EnvSpeak(body as object) as object
    g = GetGlobalAA()
    g.dl = (g.dl + 1) mod 8
    path = g.cacheRoot + "dl_" + Str(g.dl).Trim() + ".mp3"
    DeleteFile(path)
    return OryksaTvHttp_Send(g.top.tv, {method: "POST", path: "/client/tts", body: body, toFile: path}, g.hooks)
end function

' What the server answered for each line (for the app's logs; never a token).
function OryksaPresenterTask_EnvOnSpeech(body as object, res as object) as void
    g = GetGlobalAA()
    cachedRev = "-"
    if OryksaTv_HasText(body.voice_rev) then cachedRev = body.voice_rev
    info = {id: g.sayId, requestedLocale: OryksaTv_ToStr(body.locale), voice: not OryksaTv_IsFalse(body.voice), cachedRev: cachedRev, chars: Len(OryksaTv_ToStr(body.text)), ok: false, status: 0, locale: "", voiceRev: "", voiceStatus: "", interactionsSpent: "missing", bytes: 0, errorCode: ""}
    if OryksaTv_IsAA(res.error) then
        info.errorCode = res.error.code
        info.status = res.error.status
    else if OryksaTv_IsAA(res.speech) then
        sp = res.speech
        info.ok = true
        info.status = sp.status
        info.locale = sp.locale
        info.voiceRev = sp.voiceRev
        info.voiceStatus = sp.voiceStatus
        if OryksaTv_IsNum(sp.spent) then info.interactionsSpent = Str(sp.spent).Trim()
        info.bytes = sp.bytes
    else
        info.errorCode = "voice_unavailable"
    end if
    g.top.speech = info
end function

function OryksaPresenterTask_EnvOnError(e as object) as void
    g = GetGlobalAA()
    e.sayId = g.sayId
    g.top.error = e
end function

function OryksaPresenterTask_EnvMarkStale() as void
    g = GetGlobalAA()
    tv = g.top.tv
    if tv <> invalid then tv.configAtSec = 0
end function

function OryksaPresenterTask_EnvShow(line as string) as void
    g = GetGlobalAA()
    g.top.line = line
    g.top.phase = "speaking"
end function

' The subtitles one by one at reading speed, with no sound.
function OryksaPresenterTask_EnvReadOnly(lines as object) as void
    g = GetGlobalAA()
    for each l in lines
        if not m.isCurrent() then return
        m.show(l)
        if OryksaTvHttp_Sleep(OryksaTv_ReadingTimeMs(l), g.hooks) then return
    end for
end function

' The voice with the Audio node (ContentNode url = the tmp:/ MP3, streamFormat mp3), each
' subtitle line timed on it. Returns when she finishes or is stopped.
function OryksaPresenterTask_EnvPlay(file as string, lines as object) as object
    g = GetGlobalAA()
    audio = g.audio
    if audio = invalid then return {ok: false, started: false, error: OryksaTv_Error(0, "no_audio", "The presenter has no Audio node.")}
    c = CreateObject("roSGNode", "ContentNode")
    c.url = file
    c.streamFormat = "mp3"
    audio.content = c
    audio.control = "play"
    started = false
    idx = 0
    offsets = []
    clock = CreateObject("roTimespan")
    waitStart = CreateObject("roTimespan")
    while true
        msg = wait(40, g.port)
        if type(msg) = "roSGNodeEvent" then
            if msg.getField() = "state" then
                st = OryksaTv_ToStr(msg.getData())
                if st = "playing" and not started then
                    started = true
                    durMs = 0
                    d = audio.duration
                    if OryksaTv_IsNum(d) then durMs = Int(d * 1000)
                    offsets = OryksaTv_SubtitleOffsetsMs(lines, durMs)
                    m.show(lines[0])
                    idx = 1
                    clock.Mark()
                else if (st = "finished" or st = "stopped") and started then
                    return {ok: true, started: true, error: invalid}
                else if st = "error" then
                    audio.control = "stop"
                    return {ok: false, started: started, error: OryksaTv_Error(0, "audio_error", OryksaTv_TextOr(audio.errorMsg, "The voice could not be played."))}
                end if
            else if OryksaPresenterTask_Take(msg) then
                audio.control = "stop"
                return {ok: true, started: started, error: invalid, cancelled: true}
            end if
        end if
        if started then
            while idx < lines.Count() and clock.TotalMilliseconds() >= offsets[idx]
                m.show(lines[idx])
                idx = idx + 1
            end while
        else if waitStart.TotalMilliseconds() > 15000 then
            audio.control = "stop"
            return {ok: false, started: false, error: OryksaTv_Error(0, "audio_timeout", "The voice did not start.")}
        end if
    end while
    return {ok: false, started: false, error: invalid}
end function
