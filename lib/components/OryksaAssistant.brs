' ORYKSA TV SDK, piece 2: the assistant panel (render thread). The chat runs in OryksaTvTask.

sub init()
    m.msgs = []
    m.queue = []
    m.busy = false
    m.spoke = false
    m.done = false
    m.showPairing = false
    m.cfg = invalid
    m.buttons = []
    m.chatTask = invalid
    m.speakThis = false
    m.kb = invalid
    m.scroll = 0
    m.contentH = 0
    m.ownPv = invalid
    m.watchedTv = invalid
    m.watchedPv = invalid
    m.watchedPresenter = invalid
    m.dim = m.top.createChild("Rectangle")
    m.dim.color = "0x0000008A"
    m.bg = m.top.createChild("Rectangle")
    m.ring = m.top.createChild("Rectangle")
    m.avatar = m.top.createChild("Poster")
    m.avatar.loadDisplayMode = "scaleToZoom"
    m.title = m.top.createChild("Label")
    m.hint = m.top.createChild("Label")
    m.msgRing = m.top.createChild("Rectangle")
    m.msgInner = m.top.createChild("Rectangle")
    m.msgArea = m.top.createChild("Group")
    m.msgContent = m.msgArea.createChild("Group")
    m.thinking = m.top.createChild("Label")
    m.phoneLine = m.top.createChild("Label")
    m.card = m.top.createChild("OryksaPairingCard")
    m.card.autoStart = false
    m.card.visible = false
    m.card.observeField("cardHeight", "OryksaAssistant_Render")
    m.row = m.top.createChild("OryksaTvButtonRow")
    m.row.observeField("selected", "OryksaAssistant_OnButton")
    m.top.observeField("focusedChild", "OryksaAssistant_OnFocusChange")
    OryksaAssistant_Layout()
end sub

' ---------- inputs ----------

sub OryksaAssistant_OnTv()
    tv = m.top.tv
    if tv = invalid then return
    seen = false
    if m.watchedTv <> invalid then seen = m.watchedTv.isSameNode(tv)
    if not seen then
        tv.observeField("config", "OryksaAssistant_OnConfig")
        m.watchedTv = tv
    end if
    m.card.tv = tv
    if m.top.phoneVoice = invalid and m.ownPv = invalid then
        m.ownPv = CreateObject("roSGNode", "OryksaPhoneVoice")
        m.ownPv.tv = tv
        OryksaAssistant_WatchPv(m.ownPv)
    end if
    OryksaAssistant_OnConfig()
    tv.callFunc("loadConfig", {})
end sub

sub OryksaAssistant_OnPresenter()
    p = m.top.presenter
    if p = invalid then return
    seen = false
    if m.watchedPresenter <> invalid then seen = m.watchedPresenter.isSameNode(p)
    if not seen then
        p.observeField("busy", "OryksaAssistant_Render")
        m.watchedPresenter = p
    end if
end sub

sub OryksaAssistant_OnPhoneVoice()
    pv = m.top.phoneVoice
    if pv <> invalid then OryksaAssistant_WatchPv(pv)
end sub

sub OryksaAssistant_WatchPv(pv as object)
    seen = false
    if m.watchedPv <> invalid then seen = m.watchedPv.isSameNode(pv)
    if seen then return
    pv.observeField("text", "OryksaAssistant_OnPhoneText")
    pv.observeField("state", "OryksaAssistant_Render")
    m.watchedPv = pv
    m.card.phoneVoice = pv
end sub

function OryksaAssistant_Pv() as dynamic
    if m.top.phoneVoice <> invalid then return m.top.phoneVoice
    return m.ownPv
end function

' The buttons wait for the configuration, so the first question gets the focus.
sub OryksaAssistant_OnConfig()
    tv = m.top.tv
    if tv = invalid then return
    c = tv.config
    if not OryksaTv_IsAA(c) then return
    if not c.DoesExist("locale") then return
    m.cfg = c
    m.buttons = OryksaAssistant_VisibleButtons(c)
    labels = []
    for each b in m.buttons
        labels.Push(b.label)
    end for
    m.row.labels = labels
    m.row.focusIndex = 0
    OryksaAssistant_RenderMessages()
    OryksaAssistant_Render()
end sub

function OryksaAssistant_VisibleButtons(cfg as object) as object
    return OryksaTv_AssistantButtons(cfg)
end function

function OryksaAssistant_Cfg() as object
    if OryksaTv_IsAA(m.cfg) then return m.cfg
    return OryksaTvUi_Config(m.top.tv)
end function

' ---------- the conversation ----------

' Sends [params] (a text, or {text}) as if the person had said it.
function sendMessage(params as dynamic) as dynamic
    t = OryksaTv_ToStr(params)
    if OryksaTv_IsAA(params) then t = OryksaTv_ToStr(params.text)
    OryksaAssistant_Send(t)
    return true
end function

sub OryksaAssistant_Send(text as string)
    t = text.Trim()
    if t = "" or m.done then return
    tv = m.top.tv
    if tv = invalid then return
    if m.busy then
        m.queue.Push(t)
        return
    end if
    m.msgs.Push({mine: true, text: t})
    m.busy = true
    OryksaAssistant_RenderMessages()
    OryksaAssistant_Render()
    cfg = OryksaAssistant_Cfg()
    m.speakThis = not OryksaTv_IsFalse(OryksaTv_Get(cfg.rules, "speakReplies"))
    task = CreateObject("roSGNode", "OryksaTvTask")
    task.tv = tv
    task.job = {kind: "chat", message: t, voice: m.speakThis, appContext: m.top.appContext}
    task.observeField("result", "OryksaAssistant_OnReply")
    m.chatTask = task
    task.control = "RUN"
end sub

sub OryksaAssistant_OnReply(event as object)
    res = event.getData()
    m.chatTask = invalid
    m.busy = false
    if m.done then return
    if not OryksaTv_IsAA(res) then res = {}
    if OryksaTv_IsTrue(res.cancelled) then
        OryksaAssistant_Render()
        return
    end if
    cfg = OryksaAssistant_Cfg()
    ok = OryksaTv_IsTrue(res.ok) and OryksaTv_HasText(res.reply)
    if ok then
        reply = res.reply.Trim()
    else
        reply = OryksaTv_Text(cfg, "error", invalid)
    end if
    m.msgs.Push({mine: false, text: reply})
    OryksaAssistant_RenderMessages()
    OryksaAssistant_Render()
    p = m.top.presenter
    if ok and m.speakThis and p <> invalid then
        m.spoke = true
        speech = OryksaTv_ToStr(res.speech).Trim()
        if speech = "" then speech = reply
        p.callFunc("say", {text: speech})
    end if
    if m.queue.Count() > 0 then OryksaAssistant_Send(m.queue.Shift())
end sub

sub OryksaAssistant_OnPhoneText()
    pv = OryksaAssistant_Pv()
    if pv <> invalid then OryksaAssistant_Send(pv.text)
end sub

' ---------- buttons, keyboard, closing ----------

sub OryksaAssistant_OnButton()
    i = m.row.selected
    if i < 0 or i >= m.buttons.Count() then return
    b = m.buttons[i]
    if b.kind = "message" then
        OryksaAssistant_Send(b.message)
    else if b.kind = "phone_voice" then
        m.showPairing = not m.showPairing
        m.card.visible = m.showPairing
        pv = OryksaAssistant_Pv()
        if m.showPairing and pv <> invalid then
            if not pv.active then pv.callFunc("start", {})
        end if
        OryksaAssistant_Render()
    else if b.kind = "type" then
        OryksaAssistant_Type()
    else if b.kind = "close" then
        OryksaAssistant_Close()
    end if
end sub

' The Roku keyboard. Only the Send button sends; Back closes it without sending.
sub OryksaAssistant_Type()
    cfg = OryksaAssistant_Cfg()
    kb = CreateObject("roSGNode", "StandardKeyboardDialog")
    if kb = invalid then kb = CreateObject("roSGNode", "KeyboardDialog")
    if kb = invalid then return
    kb.title = OryksaTv_Text(cfg, "type_message", invalid)
    kb.buttons = [OryksaTv_Text(cfg, "send", invalid), OryksaTv_Text(cfg, "close", invalid)]
    kb.observeField("buttonSelected", "OryksaAssistant_OnKbButton")
    kb.observeField("wasClosed", "OryksaAssistant_OnKbClosed")
    m.kb = kb
    m.top.getScene().dialog = kb
end sub

sub OryksaAssistant_OnKbButton()
    kb = m.kb
    if kb = invalid then return
    t = ""
    if kb.buttonSelected = 0 then
        t = OryksaTv_ToStr(kb.text).Trim()
        if t = "" then return
    end if
    kb.close = true
    m.kb = invalid
    m.row.setFocus(true)
    if t <> "" then OryksaAssistant_Send(t)
end sub

sub OryksaAssistant_OnKbClosed()
    if m.kb = invalid then return
    m.kb = invalid
    m.row.setFocus(true)
end sub

function closePanel(params as dynamic) as dynamic
    OryksaAssistant_Close()
    return true
end function

sub OryksaAssistant_Close()
    p = m.top.presenter
    if m.spoke and p <> invalid then
        if p.busy then p.callFunc("stopSpeaking", {})
    end if
    if m.chatTask <> invalid then m.chatTask.cancel = true
    m.done = true
    m.top.closed = true
end sub

' ---------- the remote ----------

sub OryksaAssistant_OnFocusChange()
    if m.top.hasFocus() then
        ' The panel got the focus: it goes to the buttons.
        m.row.setFocus(true)
        m.done = false
    end if
    OryksaAssistant_Render()
end sub

function OryksaAssistant_Step() as float
    return m.msgH * 0.6
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if key = "back" then
        OryksaAssistant_Close()
        return true
    end if
    cardHasRetry = false
    pv = OryksaAssistant_Pv()
    if m.showPairing and pv <> invalid then cardHasRetry = OryksaTv_PairEnded(pv.state)
    maxScroll = m.contentH - m.msgH
    if maxScroll < 0 then maxScroll = 0
    if key = "up" then
        if m.msgArea.hasFocus() then
            if m.scroll > 1 then OryksaAssistant_ScrollTo(m.scroll - OryksaAssistant_Step())
            return true
        end if
        if m.row.isInFocusChain() and cardHasRetry then
            m.card.setFocus(true)
            return true
        end if
        if m.msgs.Count() > 0 then
            m.msgArea.setFocus(true)
            return true
        end if
        return true
    else if key = "down" then
        if m.msgArea.hasFocus() then
            if m.scroll < maxScroll - 1 then
                OryksaAssistant_ScrollTo(m.scroll + OryksaAssistant_Step())
            else if cardHasRetry then
                m.card.setFocus(true)
            else
                m.row.setFocus(true)
            end if
            return true
        end if
        if m.card.isInFocusChain() then
            m.row.setFocus(true)
            return true
        end if
        return true
    end if
    return false
end function

sub OryksaAssistant_ScrollTo(y as float)
    maxScroll = m.contentH - m.msgH
    if maxScroll < 0 then maxScroll = 0
    v = y
    if v > maxScroll then v = maxScroll
    if v < 0 then v = 0
    m.scroll = v
    m.msgContent.translation = [12 * m.u, 12 * m.u - m.scroll]
end sub

' ---------- drawing ----------

sub OryksaAssistant_Layout()
    w = m.top.screenWidth
    h = m.top.screenHeight
    u = OryksaTvUi_Unit(w, h)
    m.u = u
    if m.top.sidePanel then
        panelW = w * 0.42
        if panelW < 700 * u then panelW = 700 * u
        m.panelX = w - panelW
        m.padX = 40 * u
        m.padY = 40 * u
        m.dim.visible = true
        m.dim.width = w
        m.dim.height = h
    else
        panelW = w
        m.panelX = 0
        m.padX = w * 0.05
        m.padY = h * 0.05
        m.dim.visible = false
    end if
    m.panelW = panelW
    m.innerW = panelW - 2 * m.padX
    m.x0 = m.panelX + m.padX
    m.bg.translation = [m.panelX, 0]
    m.bg.width = panelW
    m.bg.height = h
    av = 96 * u
    m.ring.translation = [m.x0, m.padY]
    m.ring.width = av
    m.ring.height = av
    m.avatar.translation = [m.x0 + av * 0.05, m.padY + av * 0.05]
    m.avatar.width = av * 0.9
    m.avatar.height = av * 0.9
    OryksaTvUi_SetFont(m.title, 44 * u, true)
    m.title.translation = [m.x0 + av + 24 * u, m.padY + 4 * u]
    m.title.width = m.innerW - av - 24 * u
    OryksaTvUi_SetFont(m.hint, 24 * u, false)
    m.hint.translation = [m.x0 + av + 24 * u, m.padY + 4 * u + 44 * u * 1.3 + 6 * u]
    m.hint.width = m.innerW - av - 24 * u
    OryksaTvUi_SetFont(m.thinking, 28 * u, false)
    OryksaTvUi_SetFont(m.phoneLine, 28 * u, true)
    m.card.unit = u
    m.row.unit = u
    m.row.viewportWidth = m.innerW
    m.msgTop = m.padY + av + 24 * u
    OryksaAssistant_RenderMessages()
    OryksaAssistant_Render()
end sub

sub OryksaAssistant_Repaint()
    OryksaAssistant_RenderMessages()
    OryksaAssistant_Render()
end sub

sub OryksaAssistant_Render()
    u = m.u
    h = m.top.screenHeight
    cfg = OryksaAssistant_Cfg()
    m.bg.color = m.top.background
    m.title.text = OryksaTv_Text(cfg, "assistant_title", invalid)
    m.title.color = m.top.textColor
    m.hint.text = OryksaTv_Text(cfg, "assistant_hint", invalid)
    m.hint.color = m.top.muted
    if m.avatar.uri <> cfg.presenterAvatar then m.avatar.uri = cfg.presenterAvatar
    speaking = false
    p = m.top.presenter
    if p <> invalid then speaking = p.busy
    if speaking then
        m.ring.color = m.top.accent
    else
        m.ring.color = m.top.surface
    end if
    m.row.surface = m.top.surface
    m.row.accent = m.top.accent
    m.row.textColor = m.top.textColor
    m.row.focusColor = m.top.focusColor
    m.card.surface = m.top.surface
    m.card.textColor = m.top.textColor
    m.card.muted = m.top.muted
    m.card.accent = m.top.accent
    m.card.focusColor = m.top.focusColor
    rowH = m.row.rowHeight
    if rowH <= 0 then rowH = 72 * u
    rowY = h - m.padY - 12 * u - rowH
    m.row.translation = [m.x0, rowY]
    bottom = rowY - 24 * u
    m.card.visible = m.showPairing
    if m.showPairing then
        ch = m.card.cardHeight
        m.card.translation = [m.x0, bottom - ch]
        bottom = bottom - ch - 20 * u
    end if
    lineH = 28 * u * 1.3
    phoneKey = ""
    pv = OryksaAssistant_Pv()
    if not m.showPairing and pv <> invalid then phoneKey = OryksaTv_PanelPhoneStatusKey(pv.state)
    m.phoneLine.visible = phoneKey <> ""
    if phoneKey <> "" then
        m.phoneLine.text = OryksaTv_Text(cfg, phoneKey, invalid)
        m.phoneLine.color = m.top.accent
        m.phoneLine.translation = [m.x0, bottom - lineH]
        bottom = bottom - lineH - 12 * u
    end if
    m.thinking.visible = m.busy
    if m.busy then
        m.thinking.text = OryksaTv_Text(cfg, "thinking", invalid)
        m.thinking.color = m.top.muted
        m.thinking.translation = [m.x0, bottom - lineH]
        bottom = bottom - lineH - 12 * u
    end if
    msgH = bottom - m.msgTop
    if msgH < 100 * u then msgH = 100 * u
    m.msgH = msgH - 24 * u
    ring = 5 * u
    focused = m.msgArea.hasFocus()
    m.msgRing.visible = focused
    m.msgRing.color = m.top.focusColor
    m.msgRing.translation = [m.x0 - ring, m.msgTop - ring]
    m.msgRing.width = m.innerW + 2 * ring
    m.msgRing.height = msgH + 2 * ring
    m.msgInner.color = m.top.background
    m.msgInner.translation = [m.x0, m.msgTop]
    m.msgInner.width = m.innerW
    m.msgInner.height = msgH
    m.msgArea.translation = [m.x0, m.msgTop]
    m.msgArea.clippingRect = [0, 0, m.innerW, msgH]
    OryksaAssistant_ScrollTo(m.scroll)
end sub

' The messages: hers on the left, the person's on the right, the newest in view.
sub OryksaAssistant_RenderMessages()
    if not OryksaTv_IsNum(m.u) then return
    u = m.u
    m.msgContent.removeChildrenIndex(m.msgContent.getChildCount(), 0)
    cfg = OryksaAssistant_Cfg()
    you = OryksaTv_Text(cfg, "you", invalid)
    ai = cfg.presenterName
    areaW = m.innerW - 24 * u
    first = 0
    if m.msgs.Count() > 50 then first = m.msgs.Count() - 50
    y = 0
    for i = first to m.msgs.Count() - 1
        msg = m.msgs[i]
        limit = m.top.screenWidth * 0.7
        if msg.mine then limit = m.top.screenWidth * 0.5
        if limit > areaW then limit = areaW
        g = m.msgContent.createChild("Group")
        bubble = g.createChild("Rectangle")
        who = OryksaTvUi_Label(g, 24 * u, true)
        body = OryksaTvUi_Label(g, 28 * u, false)
        if msg.mine then
            who.text = you
            bubble.color = OryksaTvUi_WithAlpha(m.top.accent, 89)
        else
            who.text = ai
            bubble.color = m.top.surface
        end if
        who.color = m.top.muted
        body.color = m.top.textColor
        body.text = msg.text
        inner = limit - 56 * u
        bodyW = OryksaTvUi_TextWidth(body, 28 * u)
        if bodyW > inner then
            bodyW = inner
            body.wrap = true
        end if
        body.width = bodyW
        whoW = OryksaTvUi_TextWidth(who, 24 * u)
        bodyH = OryksaTvUi_TextHeight(body, 28 * u, 1)
        bw = bodyW
        if whoW > bw then bw = whoW
        bw = bw + 56 * u
        bh = 18 * u + 24 * u * 1.3 + 6 * u + bodyH + 18 * u
        bubble.width = bw
        bubble.height = bh
        who.translation = [28 * u, 18 * u]
        body.translation = [28 * u, 18 * u + 24 * u * 1.3 + 6 * u]
        x = 0
        if msg.mine then x = areaW - bw
        g.translation = [x, y]
        y = y + bh + 16 * u
    end for
    m.contentH = y
    ' The newest message in view.
    if OryksaTv_IsNum(m.msgH) then OryksaAssistant_ScrollTo(m.contentH)
end sub
