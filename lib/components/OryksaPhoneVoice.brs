' ORYKSA TV SDK, piece 3: the phone as the microphone (render thread). The pairing and the
' long-poll run in OryksaPhoneVoiceTask.

sub init()
    m.task = invalid
    m.cmdN = 0
end sub

' Every command has its own id, so the task runs each one once.
sub OryksaPhoneVoice_Command(op as string)
    m.cmdN = m.cmdN + 1
    m.task.command = {op: op, id: "pv" + Str(m.cmdN).Trim()}
end sub

sub OryksaPhoneVoice_OnTv()
    OryksaPhoneVoice_Task()
end sub

function OryksaPhoneVoice_Task() as dynamic
    tv = m.top.tv
    if tv = invalid then return invalid
    if m.task = invalid then
        m.task = CreateObject("roSGNode", "OryksaPhoneVoiceTask")
        m.task.observeField("phoneState", "OryksaPhoneVoice_OnState")
        m.task.observeField("pairing", "OryksaPhoneVoice_OnPairing")
        m.task.observeField("text", "OryksaPhoneVoice_OnText")
        m.task.observeField("lastError", "OryksaPhoneVoice_OnError")
        m.task.tv = tv
        m.task.control = "RUN"
    else
        m.task.tv = tv
    end if
    return m.task
end function

' Asks the server for a code and waits for the phone. Does nothing while already active.
function start(params as dynamic) as dynamic
    t = OryksaPhoneVoice_Task()
    if t = invalid then
        m.top.lastError = OryksaTv_Error(0, "no_tv", "Set the phone voice's tv field first.")
        m.top.state = "error"
        return false
    end if
    t.pollWaitSec = m.top.pollWaitSec
    t.retryPauseMs = m.top.retryPauseMs
    OryksaPhoneVoice_Command("start")
    return true
end function

' Ends the pairing (the phone page stops sending).
function stopPairing(params as dynamic) as dynamic
    if m.task <> invalid then OryksaPhoneVoice_Command("stop")
    return true
end function

' A new code: ends the current pairing and starts another.
function restart(params as dynamic) as dynamic
    t = OryksaPhoneVoice_Task()
    if t = invalid then return false
    OryksaPhoneVoice_Command("restart")
    return true
end function

sub OryksaPhoneVoice_OnState()
    s = m.task.phoneState
    m.top.state = s
    a = OryksaTv_PhoneIsActive(s)
    if m.top.active <> a then m.top.active = a
end sub

sub OryksaPhoneVoice_OnPairing()
    m.top.pairing = m.task.pairing
end sub

sub OryksaPhoneVoice_OnText()
    t = m.task.text
    m.top.lastText = t
    m.top.text = t
end sub

sub OryksaPhoneVoice_OnError()
    m.top.lastError = m.task.lastError
end sub
