' ORYKSA TV SDK: the QR card of the phone voice (render thread).

sub init()
    m.bg = m.top.createChild("Rectangle")
    m.qrBg = m.top.createChild("Rectangle")
    m.qrBg.color = "0xFFFFFFFF"
    m.qr = m.top.createChild("Poster")
    m.qr.loadDisplayMode = "scaleToFit"
    m.qr.observeField("loadStatus", "OryksaPairingCard_Render")
    m.qrCode = m.top.createChild("Label")
    m.qrCode.horizAlign = "center"
    m.qrCode.vertAlign = "center"
    m.qrCode.color = "0x000000FF"
    m.title = m.top.createChild("Label")
    m.scan = m.top.createChild("Label")
    m.scan.wrap = true
    m.stepCode = m.top.createChild("Label")
    m.stepCode.wrap = true
    m.codeLabel = m.top.createChild("Label")
    m.status = m.top.createChild("Label")
    m.lastLine = m.top.createChild("Label")
    m.lastLine.wrap = true
    m.lastLine.maxLines = 2
    m.retry = m.top.createChild("OryksaTvButtonRow")
    m.retry.observeField("selected", "OryksaPairingCard_OnRetry")
    m.retryLabel = ""
    m.fontUnit = -1
    m.observedPv = invalid
    m.observedTv = invalid
    m.top.observeField("focusedChild", "OryksaPairingCard_OnFocus")
    OryksaPairingCard_Render()
end sub

sub OryksaPairingCard_OnTv()
    tv = m.top.tv
    if tv = invalid then return
    OryksaPairingCard_WatchTv(tv)
    OryksaPairingCard_Render()
end sub

sub OryksaPairingCard_WatchTv(tv as object)
    seen = false
    if m.observedTv <> invalid then seen = m.observedTv.isSameNode(tv)
    if not seen then
        tv.observeField("config", "OryksaPairingCard_Render")
        m.observedTv = tv
    end if
end sub

sub OryksaPairingCard_OnPhoneVoice()
    pv = m.top.phoneVoice
    if pv = invalid then return
    seen = false
    if m.observedPv <> invalid then seen = m.observedPv.isSameNode(pv)
    if not seen then
        pv.observeField("state", "OryksaPairingCard_Render")
        pv.observeField("pairing", "OryksaPairingCard_Render")
        pv.observeField("lastText", "OryksaPairingCard_Render")
        m.observedPv = pv
    end if
    if m.top.tv = invalid and pv.tv <> invalid then OryksaPairingCard_WatchTv(pv.tv)
    if m.top.autoStart and not pv.active then pv.callFunc("start", {})
    OryksaPairingCard_Render()
end sub

sub OryksaPairingCard_OnRetry()
    pv = m.top.phoneVoice
    if pv <> invalid then pv.callFunc("restart", {})
end sub

sub OryksaPairingCard_OnFocus()
    pv = m.top.phoneVoice
    if pv = invalid then return
    if OryksaTv_PairEnded(pv.state) and m.top.hasFocus() then m.retry.setFocus(true)
end sub

sub OryksaPairingCard_Fonts(u as float)
    if m.fontUnit = u then return
    m.fontUnit = u
    OryksaTvUi_SetFont(m.qrCode, 44 * u, true)
    OryksaTvUi_SetFont(m.title, 44 * u, true)
    OryksaTvUi_SetFont(m.scan, 28 * u, false)
    OryksaTvUi_SetFont(m.stepCode, 28 * u, false)
    OryksaTvUi_SetFont(m.codeLabel, 64 * u, true)
    OryksaTvUi_SetFont(m.status, 28 * u, true)
    OryksaTvUi_SetFont(m.lastLine, 28 * u, false)
end sub

sub OryksaPairingCard_Render()
    u = m.top.unit
    if u <= 0 then u = 1
    OryksaPairingCard_Fonts(u)
    pv = m.top.phoneVoice
    tv = m.top.tv
    if tv = invalid and pv <> invalid then tv = pv.tv
    cfg = OryksaTvUi_Config(tv)
    st = "idle"
    p = invalid
    heard = ""
    if pv <> invalid then
        st = pv.state
        p = pv.pairing
        heard = pv.lastText
    end if
    showQr = OryksaTv_PairShowsQr(st, p)
    ended = OryksaTv_PairEnded(st)
    pad = 32 * u
    qr = 300 * u
    colW = 760 * u
    x = pad
    m.qrBg.visible = showQr
    m.qr.visible = false
    m.qrCode.visible = false
    if showQr then
        m.qrBg.translation = [pad, pad]
        m.qrBg.width = qr
        m.qrBg.height = qr
        png = OryksaTv_ToStr(p.qrPngUrl)
        if png <> "" and m.qr.uri <> png then m.qr.uri = png
        if png <> "" and m.qr.loadStatus <> "failed" then
            m.qr.visible = true
            m.qr.translation = [pad + 16 * u, pad + 16 * u]
            m.qr.width = qr - 32 * u
            m.qr.height = qr - 32 * u
        else
            ' No QR picture (or it did not load): the code in its place.
            m.qrCode.visible = true
            m.qrCode.text = p.code
            m.qrCode.translation = [pad, pad]
            m.qrCode.width = qr
            m.qrCode.height = qr
        end if
        x = pad + qr + 36 * u
    end if
    y = pad
    m.title.text = OryksaTv_Text(cfg, "pair_title", invalid)
    m.title.color = m.top.textColor
    m.title.translation = [x, y]
    m.title.width = colW
    y = y + 44 * u * 1.3 + 16 * u
    m.scan.visible = showQr
    m.stepCode.visible = showQr
    m.codeLabel.visible = showQr
    if showQr then
        m.scan.text = OryksaTv_Text(cfg, "pair_step_scan", invalid)
        m.scan.color = m.top.muted
        m.scan.width = colW
        m.scan.translation = [x, y]
        y = y + OryksaTvUi_TextHeight(m.scan, 28 * u, 1) + 8 * u
        m.stepCode.text = OryksaTv_Text(cfg, "pair_step_code", {url: p.shortUrl, code: p.code})
        m.stepCode.color = m.top.muted
        m.stepCode.width = colW
        m.stepCode.translation = [x, y]
        y = y + OryksaTvUi_TextHeight(m.stepCode, 28 * u, 1) + 16 * u
        m.codeLabel.text = OryksaTv_SpacedCode(p.code)
        m.codeLabel.color = m.top.textColor
        m.codeLabel.translation = [x, y]
        y = y + 64 * u * 1.3 + 16 * u
    end if
    m.status.text = OryksaTv_Text(cfg, OryksaTv_PairStatusKey(st), invalid)
    m.status.color = m.top.accent
    m.status.translation = [x, y]
    m.status.width = colW
    y = y + 28 * u * 1.3
    m.lastLine.visible = heard <> "" and not ended
    if m.lastLine.visible then
        y = y + 8 * u
        m.lastLine.text = "“" + heard + "”"
        m.lastLine.color = m.top.textColor
        m.lastLine.width = colW
        m.lastLine.translation = [x, y]
        y = y + OryksaTvUi_TextHeight(m.lastLine, 28 * u, 1)
    end if
    m.retry.visible = ended
    if ended then
        label = OryksaTv_Text(cfg, "retry", invalid)
        if label <> m.retryLabel or m.retry.unit <> u then
            m.retryLabel = label
            m.retry.unit = u
            m.retry.viewportWidth = colW
            m.retry.labels = [label]
        end if
        m.retry.surface = m.top.accent
        m.retry.accent = m.top.accent
        m.retry.textColor = m.top.textColor
        m.retry.focusColor = m.top.focusColor
        y = y + 24 * u
        m.retry.translation = [x, y]
        y = y + m.retry.rowHeight
    end if
    h = y + pad
    if showQr and qr + 2 * pad > h then h = qr + 2 * pad
    w = x + colW + pad
    m.bg.width = w
    m.bg.height = h
    m.bg.color = m.top.surface
    m.top.cardWidth = w
    m.top.cardHeight = h
    ' The retry button takes the focus when it appears in a card that has it.
    if ended and m.top.isInFocusChain() and not m.retry.hasFocus() then m.retry.setFocus(true)
    if not ended and m.retry.hasFocus() then m.top.setFocus(true)
end sub
