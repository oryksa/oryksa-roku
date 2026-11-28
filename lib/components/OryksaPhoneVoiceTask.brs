' ORYKSA TV SDK: the phone pairing on a Task thread (S3).
' POST /client/tv/pair, then the long-poll GET /client/tv/pair/{id}/events?after=&wait=, and
' DELETE /client/tv/pair/{id} on stop. Same steps as the Flutter OryksaPhoneVoice.

sub init()
    m.top.functionName = "OryksaPhoneVoiceTask_Main"
end sub

sub OryksaPhoneVoiceTask_Main()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("command", m.port)
    m.gen = 0
    m.state = "idle"
    m.pairing = invalid
    m.pending = invalid
    m.expiresAt = 0
    m.expiredLocal = false
    m.hooks = {port: m.port, onMessage: OryksaPhoneVoiceTask_HookMessage, onTick: OryksaPhoneVoiceTask_HookTick}
    ' While ending a pairing nothing stops the DELETE, but no command is lost.
    m.keepHooks = {port: m.port, onMessage: OryksaPhoneVoiceTask_HookKeep, onTick: OryksaPhoneVoiceTask_HookNone}
    m.lastCmdId = ""
    ' A command set before this thread started observing is still in the field.
    OryksaPhoneVoiceTask_TakeCommand(m.top.command)
    while true
        if not OryksaTv_IsAA(m.pending) then
            msg = wait(0, m.port)
            OryksaPhoneVoiceTask_Take(msg)
        end if
        if OryksaTv_IsAA(m.pending) then
            cmd = m.pending
            m.pending = invalid
            op = OryksaTv_ToStr(cmd.op)
            if op = "start" then
                OryksaPhoneVoiceTask_Start()
            else if op = "stop" then
                OryksaPhoneVoiceTask_Stop()
            else if op = "restart" then
                OryksaPhoneVoiceTask_Stop()
                OryksaPhoneVoiceTask_Start()
            end if
        end if
    end while
end sub

' A command. Stop and restart end the current step now; start while active does nothing.
function OryksaPhoneVoiceTask_Take(msg as dynamic) as boolean
    if type(msg) <> "roSGNodeEvent" then return false
    if msg.getField() <> "command" then return false
    return OryksaPhoneVoiceTask_TakeCommand(msg.getData())
end function

' Each command once (by its id), even when it was both in the field at the start and observed.
function OryksaPhoneVoiceTask_TakeCommand(d as dynamic) as boolean
    g = GetGlobalAA()
    if not OryksaTv_IsAA(d) then return false
    if not d.DoesExist("op") then return false
    id = OryksaTv_ToStr(d.id)
    if id <> "" and id = g.lastCmdId then return false
    g.lastCmdId = id
    op = OryksaTv_ToStr(d.op)
    if op = "start" and OryksaTv_PhoneIsActive(g.state) then return false
    g.pending = d
    if op = "start" then return false
    g.gen = g.gen + 1
    return true
end function

function OryksaPhoneVoiceTask_HookMessage(msg as dynamic) as boolean
    return OryksaPhoneVoiceTask_Take(msg)
end function

' The code expired before the phone connected.
function OryksaPhoneVoiceTask_HookTick() as boolean
    g = GetGlobalAA()
    if g.state = "waiting" and g.expiresAt > 0 then
        if OryksaTvHttp_NowSec() >= g.expiresAt then
            g.expiredLocal = true
            return true
        end if
    end if
    return false
end function

function OryksaPhoneVoiceTask_HookKeep(msg as dynamic) as boolean
    OryksaPhoneVoiceTask_Take(msg)
    return false
end function

function OryksaPhoneVoiceTask_HookNone() as boolean
    return false
end function

sub OryksaPhoneVoiceTask_Set(s as string)
    if m.state = s then return
    m.state = s
    m.top.phoneState = s
end sub

sub OryksaPhoneVoiceTask_End(s as string)
    m.gen = m.gen + 1
    m.expiresAt = 0
    OryksaPhoneVoiceTask_Set(s)
end sub

sub OryksaPhoneVoiceTask_Start()
    if OryksaTv_PhoneIsActive(m.state) then return
    m.gen = m.gen + 1
    my = m.gen
    m.top.lastError = {}
    m.expiredLocal = false
    OryksaPhoneVoiceTask_Set("creating")
    tv = m.top.tv
    r = OryksaTvHttp_Json(tv, "POST", "/client/tv/pair", OryksaTv_PairBody(tv.locale, tv.platform), m.hooks)
    if r.cancelled or my <> m.gen then return
    if not r.ok then
        m.top.lastError = r.error
        OryksaPhoneVoiceTask_Set("error")
        return
    end if
    pp = OryksaTv_ParsePairing(r.json, OryksaTvHttp_NowSec())
    if not pp.ok then
        m.top.lastError = pp.error
        OryksaPhoneVoiceTask_Set("error")
        return
    end if
    p = pp.pairing
    m.pairing = p
    m.top.pairing = p
    m.expiresAt = p.expiresAtSec
    OryksaPhoneVoiceTask_Set("waiting")
    OryksaPhoneVoiceTask_Poll(my, p)
end sub

sub OryksaPhoneVoiceTask_Poll(my as integer, p as object)
    tv = m.top.tv
    after = 0
    while my = m.gen
        if m.state = "waiting" and m.expiresAt > 0 and OryksaTvHttp_NowSec() >= m.expiresAt then
            OryksaPhoneVoiceTask_End("expired")
            return
        end if
        path = OryksaTv_EventsPath(p.pairId, after, m.top.pollWaitSec, tv.timeoutMs)
        r = OryksaTvHttp_Json(tv, "GET", path, invalid, m.hooks)
        if r.cancelled then
            if m.expiredLocal and my = m.gen then OryksaPhoneVoiceTask_End("expired")
            return
        end if
        if my <> m.gen then return
        if not r.ok then
            d = OryksaTv_PhonePollError(r.error)
            if d = "expired" or d = "closed" then
                OryksaPhoneVoiceTask_End(d)
                return
            end if
            if OryksaTvHttp_Sleep(m.top.retryPauseMs, m.hooks) then
                if m.expiredLocal and my = m.gen then OryksaPhoneVoiceTask_End("expired")
                return
            end if
        else
            page = OryksaTv_ParseEventsPage(r.json, after)
            after = page.nextSeq
            for each ev in page.events
                if my <> m.gen then return
                s = OryksaTv_PhoneOnEvent(m.state, ev)
                if ev.kind = "paired" then m.expiresAt = 0
                if s.ended then
                    OryksaPhoneVoiceTask_End(s.state)
                    return
                end if
                OryksaPhoneVoiceTask_Set(s.state)
                if s.text <> "" then m.top.text = s.text
            end for
            e = OryksaTv_PhonePageEnd(page.state)
            if e <> "" then
                OryksaPhoneVoiceTask_End(e)
                return
            end if
        end if
    end while
end sub

sub OryksaPhoneVoiceTask_Stop()
    m.gen = m.gen + 1
    p = m.pairing
    m.pairing = invalid
    m.expiresAt = 0
    m.top.pairing = {}
    OryksaPhoneVoiceTask_Set("idle")
    if OryksaTv_IsAA(p) then
        OryksaTvHttp_Json(m.top.tv, "DELETE", OryksaTv_PairPath(p.pairId), invalid, m.keepHooks)
    end if
end sub
