' Live test of the presenter's charging path against the REAL ORYKSA server, OFF the Roku: the library's
' own code (OryksaTvHttp: roUrlTransfer, AsyncPostFromFileToFile to tmp:/, the response headers; the
' charge gate; the kept lines; the Task's device side, OryksaPresenterTask_Env) run by the community
' interpreter brs-node, a dev tool: it is NOT a Roku. Opt-in, it spends interactions of a TEST account:
'   ORYKSA_LIVE=1 ORYKSA_TV_TOKEN_FILE=<file> node tools/run-live.js
' The token is read from ext1:/token.txt (a temporary folder run-live.js mounts and deletes); it is
' never printed. Three lines, each charged by the ORYKSA interaction cost table: a new line with voice,
' the same line again (kept on the device, sent as cached) and a subtitles-only line.
' Off the Roku there is no Audio node: a voice line ends with the error no_audio and her subtitles at
' reading speed (the presenter's own fallback). The sound is proven only on a Roku.

sub main()
    token = ReadAsciiFile("ext1:/token.txt").Trim()
    if token = "" then
        print "ORYKSA_LIVE STOP: no token in ext1:/token.txt"
        return
    end if
    mode = ReadAsciiFile("ext1:/mode.txt").Trim()
    m.port = CreateObject("roMessagePort")
    m.turn = 1
    m.dl = 0
    m.revByLocale = {}
    m.sayId = ""
    m.audio = invalid
    m.cacheRoot = "tmp:/oryksa_tv_voice_live/"
    OryksaTvHttp_EnsureDir(m.cacheRoot)
    m.hooks = {port: m.port, onMessage: Live_HookMessage, onTick: Live_HookTick}
    tv = {simulated: false, chatToken: token, conversationId: "", clientToken: "", customerName: invalid, platform: "roku", appId: "dev", baseUrl: OryksaTv_DefaultBase(), locale: "en-US", timeoutMs: 60000, configTtlSec: 600, config: invalid, configLocale: "", configAtSec: 0, cacheRoot: m.cacheRoot}
    ' The Task's fields (here a plain associative array).
    m.top = {tv: tv, speech: invalid, error: invalid, line: "", phase: ""}

    print "ORYKSA_LIVE " + Live_Now() + " start sdk=" + OryksaTv_SdkHeader() + " platform=roku app_id=dev locale=en-US"
    cfg = OryksaTvHttp_ConfigOrFallback(tv, m.hooks)
    if not OryksaTv_IsAA(cfg) then
        print "ORYKSA_LIVE STOP: no configuration"
        return
    end if
    print "ORYKSA_LIVE " + Live_Now() + " config locale=" + cfg.locale + " from_server=" + Live_Bool(cfg.fromServer) + " voice_rev=" + Live_Or(cfg.voiceRev) + " suggestions=" + Str(cfg.suggestions.Count()).Trim() + " session=" + Live_Bool(OryksaTv_HasText(tv.clientToken))
    if mode = "config" then
        print "ORYKSA_LIVE END config only (nothing charged)"
        return
    end if

    line = "Hi! I am ORYKSA, your host. Use the arrows on the remote and press OK."
    Live_Say(cfg, line, true, 1)
    Live_Say(cfg, line, true, 2)
    Live_Say(cfg, "This line shows as subtitles only, with no sound.", false, 3)
    print "ORYKSA_LIVE END kept_files=" + Str(Live_KeptFiles()).Trim()
end sub

function Live_HookMessage(msg as dynamic) as boolean
    return false
end function

function Live_HookTick() as boolean
    return false
end function

function Live_Now() as string
    return CreateObject("roDateTime").ToISOString()
end function

function Live_Bool(b as dynamic) as string
    if OryksaTv_IsTrue(b) then return "true"
    return "false"
end function

function Live_Or(v as dynamic) as string
    if OryksaTv_HasText(v) then return v
    return "-"
end function

' The kept lines in the cache folder (not the downloads dl_N).
function Live_KeptFiles() as integer
    n = 0
    for each f in ListDir(m.cacheRoot)
        if Right(f, 4) = ".mp3" and Left(f, 3) <> "dl_" then n = n + 1
    end for
    return n
end function

' One line through OryksaTv_PresenterSay with the Task's own device side; prints what was sent, what
' the server answered and what was shown (never the token).
sub Live_Say(cfg as object, text as string, voice as boolean, n as integer)
    m.top.speech = invalid
    m.top.error = invalid
    m.top.line = ""
    m.top.phase = ""
    at = Live_Now()
    env = OryksaPresenterTask_Env(m.turn, cfg)
    ok = OryksaTv_PresenterSay(env, text, false, voice)
    s = m.top.speech
    out = "ORYKSA_LIVE " + at + " tts#" + Str(n).Trim()
    if OryksaTv_IsAA(s) then
        out = out + " requested=" + s.requestedLocale + " voice=" + Live_Bool(s.voice) + " cached_rev=" + s.cachedRev + " status=" + Str(s.status).Trim() + " voice_status=" + Live_Or(s.voiceStatus) + " voice_rev=" + Live_Or(s.voiceRev) + " interactions_spent=" + s.interactionsSpent + " bytes=" + Str(s.bytes).Trim()
        if s.errorCode <> "" then out = out + " error=" + s.errorCode
    else
        out = out + " NO ANSWER"
    end if
    e = m.top.error
    if OryksaTv_IsAA(e) then out = out + " presenter_error=" + OryksaTv_ToStr(e.code)
    out = out + " said=" + Live_Bool(ok) + " shown=""" + OryksaTv_ToStr(m.top.line) + """ kept_files=" + Str(Live_KeptFiles()).Trim()
    print out
end sub
