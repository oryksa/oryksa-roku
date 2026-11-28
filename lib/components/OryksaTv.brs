' ORYKSA TV SDK: the TV pieces of one channel (render thread).

sub init()
    m.jobs = {}
    m.jobN = 0
    m.configJobLocale = ""
    di = CreateObject("roDeviceInfo")
    if not OryksaTv_HasText(m.top.conversationId) then m.top.conversationId = "tv" + LCase(di.GetRandomUUID().Replace("-", ""))
    if not OryksaTv_HasText(m.top.appId) then m.top.appId = CreateObject("roAppInfo").GetID()
    m.lastLocale = OryksaTv_NormalizeLocale(m.top.locale)
    if m.lastLocale = "" then
        m.lastLocale = OryksaTv_NormalizeLocale(di.GetCurrentLocale())
        m.top.locale = m.lastLocale
    end if
    m.top.simState = OryksaTvFake_NewState()
end sub

' A new language: the configuration (texts, voice) is read again in it.
sub OryksaTvHub_OnLocale()
    l = OryksaTv_NormalizeLocale(m.top.locale)
    if l = m.lastLocale then return
    m.lastLocale = l
    m.top.configAtSec = 0
    OryksaTvHub_Job({kind: "config", refresh: true})
end sub

' Reads the configuration (kept 10 minutes; {refresh: true} reads it now). It arrives in the
' config field. When the server cannot be reached, config gets the English fallback.
function loadConfig(params as dynamic) as dynamic
    refresh = OryksaTv_IsTrue(OryksaTv_Get(params, "refresh"))
    if not refresh then
        c = m.top.config
        fresh = CreateObject("roDateTime").AsSeconds() - m.top.configAtSec < m.top.configTtlSec
        if OryksaTv_IsAA(c) and m.top.configAtSec > 0 and fresh and m.top.configLocale = OryksaTv_NormalizeLocale(m.top.locale) then return true
        ' One reading at a time for the same language: the pieces all ask when they appear.
        if m.configJobLocale = OryksaTv_NormalizeLocale(m.top.locale) then return true
    end if
    OryksaTvHub_Job({kind: "config", refresh: refresh})
    return true
end function

' The configuration is read again on the next use.
function markConfigStale(params as dynamic) as dynamic
    m.top.configAtSec = 0
    return true
end function

' client.ai: an AI task of your channel (instructions and input in, text or JSON out), charged
' by the ORYKSA interaction cost table. {instructions, input, schema, id}. The answer arrives in aiResult.
' Returns the id.
function ai(params as dynamic) as dynamic
    p = OryksaTv_Map(params)
    m.jobN = m.jobN + 1
    id = OryksaTv_ToStr(p.id)
    if id = "" then id = "ai" + Str(m.jobN).Trim()
    OryksaTvHub_Job({kind: "ai", id: id, instructions: OryksaTv_ToStr(p.instructions), input: OryksaTv_ToStr(p.input), schema: p.schema})
    return id
end function

' The server's text for {key, vars} in the current language (the English fallback when missing).
function getText(params as dynamic) as dynamic
    key = OryksaTv_ToStr(OryksaTv_Get(params, "key"))
    if OryksaTv_IsStr(params) then key = params
    return OryksaTv_Text(OryksaTvUi_Config(m.top), key, OryksaTv_Get(params, "vars"))
end function

' SIMULATED server only: what the phone does ({action: "connect" | "say" | "leave" | "expire",
' text}). For demos and tests; it does nothing with the real server.
function simulatePhone(params as dynamic) as dynamic
    if not m.top.simulated then return false
    p = OryksaTv_Map(params)
    st = m.top.simState
    if not OryksaTv_IsAA(st) then st = OryksaTvFake_NewState()
    a = OryksaTv_ToStr(p.action)
    if a = "connect" then
        OryksaTvFake_PhoneConnects(st)
    else if a = "say" then
        OryksaTvFake_PhoneSays(st, OryksaTv_ToStr(p.text))
    else if a = "leave" then
        OryksaTvFake_PhoneLeaves(st)
    else if a = "expire" then
        OryksaTvFake_Expire(st)
    else
        return false
    end if
    m.top.simState = st
    return true
end function

sub OryksaTvHub_Job(job as object)
    if job.kind = "config" then m.configJobLocale = OryksaTv_NormalizeLocale(m.top.locale)
    m.jobN = m.jobN + 1
    key = "j" + Str(m.jobN).Trim()
    t = CreateObject("roSGNode", "OryksaTvTask")
    t.id = key
    t.tv = m.top
    t.job = job
    t.observeField("result", "OryksaTvHub_OnJob")
    m.jobs[key] = t
    t.control = "RUN"
end sub

sub OryksaTvHub_OnJob(event as object)
    t = event.getRoSGNode()
    res = event.getData()
    if t <> invalid then m.jobs.Delete(t.id)
    if not OryksaTv_IsAA(res) then return
    kind = OryksaTv_ToStr(res.kind)
    if kind = "config" then
        m.configJobLocale = ""
        if not OryksaTv_IsTrue(res.ok) and not OryksaTv_IsTrue(res.cancelled) then
            l = OryksaTv_NormalizeLocale(m.top.locale)
            c = m.top.config
            sameLocale = false
            if OryksaTv_IsAA(c) then sameLocale = OryksaTv_ToStr(c.locale) <> "" and m.top.configLocale = l
            code = "unknown"
            if OryksaTv_IsAA(res.error) then code = OryksaTv_ToStr(res.error.code)
            print "ORYKSA TV: could not read the configuration (" + code + "); using the fallback."
            if not sameLocale then m.top.config = OryksaTv_FallbackConfig(l)
            if OryksaTv_IsAA(res.error) then m.top.configError = res.error
        end if
    else if kind = "ai" then
        m.top.aiResult = res
    end if
end sub

function OryksaTvHub_DeviceLocale() as string
    return OryksaTv_NormalizeLocale(CreateObject("roDeviceInfo").GetCurrentLocale())
end function
