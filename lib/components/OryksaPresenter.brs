' ORYKSA TV SDK, piece 1: the presenter on screen (render thread). The work (network, kept lines,
' voice) runs in OryksaPresenterTask.

sub init()
    m.audio = m.top.findNode("oryksaAudio")
    m.ring = m.top.createChild("Rectangle")
    m.avatar = m.top.createChild("Poster")
    m.avatar.loadDisplayMode = "scaleToZoom"
    m.box = m.top.createChild("Rectangle")
    m.nameLabel = m.top.createChild("Label")
    m.subtitle = m.top.createChild("Label")
    m.subtitle.wrap = true
    m.subtitle.maxLines = 2
    m.subtitle.vertAlign = "top"
    m.task = invalid
    m.observedTv = invalid
    m.cmdN = 0
    m.capturing = false
    m.prevFocus = invalid
    m.top.visible = false
    OryksaPresenter_Layout()
end sub

sub OryksaPresenter_OnTv()
    tv = m.top.tv
    if tv = invalid then return
    if m.task = invalid then
        m.task = CreateObject("roSGNode", "OryksaPresenterTask")
        m.task.audio = m.audio
        m.task.observeField("phase", "OryksaPresenter_OnPhase")
        m.task.observeField("line", "OryksaPresenter_OnLine")
        m.task.observeField("text", "OryksaPresenter_OnText")
        m.task.observeField("started", "OryksaPresenter_OnStarted")
        m.task.observeField("ended", "OryksaPresenter_OnEnded")
        m.task.observeField("error", "OryksaPresenter_OnError")
        m.task.observeField("speech", "OryksaPresenter_OnSpeech")
        m.task.observeField("generated", "OryksaPresenter_OnGenerated")
        m.task.tv = tv
        m.task.control = "RUN"
    else
        m.task.tv = tv
    end if
    observed = false
    if m.observedTv <> invalid then observed = m.observedTv.isSameNode(tv)
    if not observed then
        tv.observeField("config", "OryksaPresenter_Render")
        m.observedTv = tv
    end if
    tv.callFunc("loadConfig", {})
    OryksaPresenter_Render()
end sub

' Says a text with subtitles: "text", or {text, voice (false: subtitles only), whisper}.
' Returns the id of the line (it comes back in speech, error and generated).
function say(params as dynamic) as dynamic
    p = OryksaTv_SayParams(params)
    return OryksaPresenter_Send({op: "say", text: p.text, whisper: p.whisper, voice: p.voice})
end function

' The AI writes the line in the locale ({instructions, input}, as in client.ai), then she says
' it ({voice: false}: the subtitles only). The text arrives in generated.
function sayGenerated(params as dynamic) as dynamic
    p = OryksaTv_SayParams(params)
    return OryksaPresenter_Send({op: "sayGenerated", instructions: p.instructions, input: p.input, whisper: p.whisper, voice: p.voice})
end function

' Stops her now.
function stopSpeaking(params as dynamic) as dynamic
    return OryksaPresenter_Send({op: "stop"})
end function

' For a presenter with remoteSkips false: call it from your onKeyEvent with {key, press}.
' True when the key stopped her (then return true from your onKeyEvent).
function handleKey(params as dynamic) as dynamic
    key = OryksaTv_ToStr(OryksaTv_Get(params, "key"))
    press = not OryksaTv_IsFalse(OryksaTv_Get(params, "press"))
    if press and m.top.busy and (key = "OK" or key = "back") then
        stopSpeaking({})
        return true
    end if
    return false
end function

function OryksaPresenter_Send(cmd as object) as string
    m.cmdN = m.cmdN + 1
    id = "line" + Str(m.cmdN).Trim()
    cmd.id = id
    if m.task = invalid then
        m.top.error = OryksaTv_Error(0, "no_tv", "Set the presenter's tv field first.")
        return ""
    end if
    m.task.command = cmd
    return id
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if (key = "OK" or key = "back") and (m.top.busy or m.capturing) then
        stopSpeaking({})
        return true
    end if
    return false
end function

sub OryksaPresenter_OnPhase()
    ph = m.task.phase
    m.top.phase = ph
    busy = ph <> "idle"
    if m.top.busy <> busy then m.top.busy = busy
    if busy then
        OryksaPresenter_BringToFront()
        OryksaPresenter_Capture()
    else
        OryksaPresenter_Release()
    end if
    OryksaPresenter_Render()
end sub

sub OryksaPresenter_OnLine()
    m.top.line = m.task.line
    m.subtitle.text = m.task.line
end sub

sub OryksaPresenter_OnText()
    m.top.text = m.task.text
end sub

sub OryksaPresenter_OnStarted()
    m.top.started = true
end sub

sub OryksaPresenter_OnEnded()
    m.top.ended = true
end sub

sub OryksaPresenter_OnError()
    m.top.error = m.task.error
end sub

sub OryksaPresenter_OnSpeech()
    m.top.speech = m.task.speech
end sub

sub OryksaPresenter_OnGenerated()
    m.top.generated = m.task.generated
end sub

' When she starts speaking she moves to the end of her parent's children: SceneGraph draws the last
' child on top, so a panel or a screen added after her (the assistant panel) never hides her
' subtitles. Done before she takes the focus.
sub OryksaPresenter_BringToFront()
    par = m.top.getParent()
    if par = invalid then return
    n = par.getChildCount()
    if n < 2 then return
    last = par.getChild(n - 1)
    if last <> invalid then
        if last.isSameNode(m.top) then return
    end if
    par.removeChild(m.top)
    par.appendChild(m.top)
end sub

' While she speaks she holds the focus, so OK and Back reach her first.
sub OryksaPresenter_Capture()
    if m.capturing or not m.top.remoteSkips then return
    leaf = OryksaTvUi_FocusLeaf(m.top.getScene())
    if leaf <> invalid then
        if leaf.isSameNode(m.top) then return
    end if
    m.prevFocus = leaf
    m.capturing = true
    m.top.setFocus(true)
end sub

' The focus goes back where it was (when nobody moved it meanwhile).
sub OryksaPresenter_Release()
    if not m.capturing then return
    m.capturing = false
    prev = m.prevFocus
    m.prevFocus = invalid
    if prev = invalid or not m.top.hasFocus() then return
    if prev.getScene() <> invalid then prev.setFocus(true)
end sub

sub OryksaPresenter_Layout()
    w = m.top.screenWidth
    h = m.top.screenHeight
    u = OryksaTvUi_Unit(w, h)
    safeX = w * 0.05
    safeY = h * 0.05
    av = 140 * u
    m.ring.width = av
    m.ring.height = av
    m.ring.translation = [safeX, h - safeY - av]
    inset = av * 0.05
    m.avatar.width = av - 2 * inset
    m.avatar.height = av - 2 * inset
    m.avatar.translation = [safeX + inset, h - safeY - av + inset]
    boxX = safeX + av + 28 * u
    boxW = w - safeX - boxX
    padX = 36 * u
    padY = 24 * u
    nameSize = 24 * u
    subSize = 40 * u
    subH = subSize * 1.3 * 2
    boxH = padY * 2 + nameSize * 1.3 + 8 * u + subH
    boxY = h - safeY - boxH
    m.box.translation = [boxX, boxY]
    m.box.width = boxW
    m.box.height = boxH
    OryksaTvUi_SetFont(m.nameLabel, nameSize, true)
    m.nameLabel.translation = [boxX + padX, boxY + padY]
    m.nameLabel.width = boxW - 2 * padX
    m.nameLabel.height = nameSize * 1.3
    OryksaTvUi_SetFont(m.subtitle, subSize, true)
    m.subtitle.translation = [boxX + padX, boxY + padY + nameSize * 1.3 + 8 * u]
    m.subtitle.width = boxW - 2 * padX
    m.subtitle.height = subH
    OryksaPresenter_Render()
end sub

sub OryksaPresenter_Render()
    m.top.visible = m.top.busy or m.top.showWhenIdle
    cfg = OryksaTvUi_Config(m.top.tv)
    m.nameLabel.text = cfg.presenterName
    if m.avatar.uri <> cfg.presenterAvatar then m.avatar.uri = cfg.presenterAvatar
    if m.top.phase = "speaking" then
        m.ring.color = m.top.accent
    else
        m.ring.color = m.top.surface
    end if
    m.box.color = m.top.subtitleBackground
    m.nameLabel.color = m.top.accent
    m.subtitle.color = m.top.textColor
    m.subtitle.text = m.top.line
end sub
