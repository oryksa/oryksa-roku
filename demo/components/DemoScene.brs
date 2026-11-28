' The ORYKSA TV SDK demo screen. A TEST channel: the mode, the platform, the locale codes and
' what the server answered for each presenter line go to the debug console (telnet port 8085),
' never the token.

sub init()
    m.tv = CreateObject("roSGNode", "OryksaTv")
    token = DemoScene_ChatToken()
    m.simulated = token = ""
    if m.simulated then
        m.tv.simulated = true
    else
        m.tv.chatToken = token
    end if
    m.tv.platform = "roku"
    m.locale = DemoInitialLocale(CreateObject("roDeviceInfo").GetCurrentLocale())
    m.tv.locale = m.locale
    mode = "REAL"
    if m.simulated then mode = "SIMULATED"
    print "ORYKSA_TV_DEMO start mode=" + mode + " platform=" + m.tv.platform + " locale=" + m.locale + " sdk=" + OryksaTv_SdkHeader()

    m.title = m.top.findNode("title")
    OryksaTvUi_SetFont(m.title, 44, true)
    m.simBox = m.top.findNode("simBox")
    m.simLabel = m.top.findNode("simLabel")
    OryksaTvUi_SetFont(m.simLabel, 24, true)
    m.localeLabel = m.top.findNode("localeLabel")
    OryksaTvUi_SetFont(m.localeLabel, 28, false)
    m.phoneLabel = m.top.findNode("phoneLabel")
    OryksaTvUi_SetFont(m.phoneLabel, 28, false)
    m.overlay = m.top.findNode("overlay")
    m.card = m.top.findNode("card")
    m.card.observeField("cardHeight", "DemoScene_PlaceCard")
    m.simHint = m.top.findNode("simHint")
    OryksaTvUi_SetFont(m.simHint, 28, false)
    m.presenter = m.top.findNode("presenter")
    m.presenter.observeField("speech", "DemoScene_OnSpeech")
    m.presenter.observeField("error", "DemoScene_OnPresenterError")
    m.presenter.observeField("started", "DemoScene_OnPresenterStarted")
    m.presenter.observeField("ended", "DemoScene_OnPresenterEnded")
    m.presenter.tv = m.tv

    m.phone = CreateObject("roSGNode", "OryksaPhoneVoice")
    m.phone.tv = m.tv
    m.phone.observeField("text", "DemoScene_OnPhoneText")
    m.phone.observeField("state", "DemoScene_OnPhoneState")
    m.card.tv = m.tv

    m.tv.observeField("config", "DemoScene_OnConfig")
    m.buttons = m.top.findNode("buttons")
    m.buttons.observeField("selected", "DemoScene_OnButton")
    m.panel = invalid
    m.lastPhone = ""
    m.labelsKey = ""
    DemoScene_Render()
    m.buttons.setFocus(true)
    m.tv.callFunc("loadConfig", {})
end sub

' The chat token of a REAL test build (config.local.json in the zip), or "". Never printed.
function DemoScene_ChatToken() as string
    path = "pkg:/config.local.json"
    if not CreateObject("roFileSystem").Exists(path) then return ""
    text = ReadAsciiFile(path)
    j = OryksaTv_ParseJson(text)
    return OryksaTv_TextOr(OryksaTv_Get(j, "chat_token"), "")
end function

sub DemoScene_Render()
    s = DemoStrings(m.locale)
    m.title.text = s.title
    m.simBox.visible = m.simulated
    m.simLabel.visible = m.simulated
    if m.simulated then
        m.simLabel.text = s.simulated
        m.simBox.width = OryksaTvUi_TextWidth(m.simLabel, 24) + 40
    end if
    m.localeLabel.text = s.language + ": " + s.language_name
    if m.lastPhone <> "" then
        m.phoneLabel.text = s.phone_last + ": “" + m.lastPhone + "”"
    else
        m.phoneLabel.text = ""
    end if
    ' The phone button: the label the server gives (tv.actions phone_voice), else the demo's own.
    phone = s.phone
    cfg = m.tv.config
    if OryksaTv_IsAA(cfg) then
        if OryksaTv_ToStr(cfg.locale) = OryksaTv_SimResolveLocale(m.locale) then
            for each a in OryksaTv_List(cfg.actions)
                if a.kind = "phone_voice" then phone = a.label
            end for
        end if
    end if
    labels = [s.presenter, s.assistant, phone, s.change_language, s.subtitles]
    key = FormatJson(labels)
    if key <> m.labelsKey then
        m.labelsKey = key
        m.buttons.labels = labels
    end if
    m.simHint.visible = m.simulated
    m.simHint.text = s.sim_phone
end sub

sub DemoScene_OnConfig()
    c = m.tv.config
    if OryksaTv_IsAA(c) then
        if c.DoesExist("locale") then print "ORYKSA_TV_DEMO config requested=" + m.locale + " locale=" + c.locale + " from_server=" + DemoScene_Bool(c.fromServer) + " voice_rev=" + OryksaTv_ToStr(c.voiceRev)
    end if
    DemoScene_Render()
end sub

sub DemoScene_OnButton()
    s = DemoStrings(m.locale)
    i = m.buttons.selected
    if i = 0 then
        m.presenter.callFunc("say", {text: s.welcome})
    else if i = 1 then
        DemoScene_OpenAssistant()
    else if i = 2 then
        DemoScene_OpenPhone()
    else if i = 3 then
        DemoScene_NextLocale()
    else if i = 4 then
        m.presenter.callFunc("say", {text: s.subtitles_line, voice: false})
    end if
end sub

' Changes everything at once: the screen, the server's texts and the voice.
sub DemoScene_NextLocale()
    list = DemoLocales()
    i = 0
    for k = 0 to list.Count() - 1
        if list[k] = m.locale then i = k
    end for
    m.locale = list[(i + 1) mod list.Count()]
    m.tv.locale = m.locale
    print "ORYKSA_TV_DEMO locale=" + m.locale
    DemoScene_Render()
end sub

sub DemoScene_OpenAssistant()
    if m.panel <> invalid then return
    p = CreateObject("roSGNode", "OryksaAssistant")
    p.tv = m.tv
    p.presenter = m.presenter
    p.phoneVoice = m.phone
    p.observeField("closed", "DemoScene_OnPanelClosed")
    m.top.appendChild(p)
    m.panel = p
    p.setFocus(true)
end sub

sub DemoScene_OnPanelClosed()
    if m.panel = invalid then return
    m.top.removeChild(m.panel)
    m.panel = invalid
    m.buttons.setFocus(true)
end sub

sub DemoScene_OpenPhone()
    m.overlay.visible = true
    if m.card.phoneVoice = invalid then
        m.card.phoneVoice = m.phone
    else if not m.phone.active then
        m.phone.callFunc("start", {})
    end if
    DemoScene_PlaceCard()
    m.card.setFocus(true)
end sub

sub DemoScene_ClosePhone()
    m.overlay.visible = false
    m.buttons.setFocus(true)
end sub

sub DemoScene_PlaceCard()
    w = m.card.cardWidth
    h = m.card.cardHeight
    m.card.translation = [(1920 - w) / 2, (1080 - h) / 2]
    m.simHint.translation = [96, (1080 + h) / 2 + 30]
end sub

' SIMULATED server only: the phone connects, then says a sentence.
sub DemoScene_SimulatePhone()
    s = DemoStrings(m.locale)
    st = m.phone.state
    if st = "waiting" then
        m.tv.callFunc("simulatePhone", {action: "connect"})
    else if st = "paired" or st = "listening" then
        m.tv.callFunc("simulatePhone", {action: "say", text: s.sim_phone_text})
    end if
end sub

sub DemoScene_OnPhoneText()
    m.lastPhone = m.phone.text
    print "ORYKSA_TV_DEMO phone text chars=" + Str(Len(m.lastPhone)).Trim()
    DemoScene_Render()
end sub

sub DemoScene_OnPhoneState()
    print "ORYKSA_TV_DEMO phone state=" + m.phone.state
    p = m.phone.pairing
    if m.phone.state = "waiting" and OryksaTv_IsAA(p) then
        ' The code is on the TV screen anyway; it is short-lived and serves once.
        print "ORYKSA_TV_DEMO pair ok code=" + OryksaTv_ToStr(p.code) + " expires_in=" + OryksaTv_ToStr(p.expiresIn) + "s"
    end if
end sub

' What the server answered for each presenter line (the proof of the charging).
sub DemoScene_OnSpeech()
    s = m.presenter.speech
    if not OryksaTv_IsAA(s) then return
    line = "ORYKSA_TV_DEMO tts requested=" + OryksaTv_ToStr(s.requestedLocale) + " voice=" + DemoScene_Bool(s.voice) + " cached_rev=" + OryksaTv_ToStr(s.cachedRev)
    line = line + " status=" + OryksaTv_ToStr(s.status) + " server_locale=" + OryksaTv_ToStr(s.locale) + " voice_rev=" + OryksaTv_ToStr(s.voiceRev) + " voice_status=" + OryksaTv_ToStr(s.voiceStatus)
    line = line + " interactions_spent=" + OryksaTv_ToStr(s.interactionsSpent) + " bytes=" + OryksaTv_ToStr(s.bytes) + " chars=" + OryksaTv_ToStr(s.chars)
    if OryksaTv_HasText(s.errorCode) then line = line + " error=" + s.errorCode
    print line
end sub

sub DemoScene_OnPresenterError()
    e = m.presenter.error
    if OryksaTv_IsAA(e) then print "ORYKSA_TV_DEMO presenter error code=" + OryksaTv_ToStr(e.code) + " status=" + OryksaTv_ToStr(e.status) + " message=" + OryksaTv_ToStr(e.message)
end sub

' She starts speaking: a channel lowers its music or video here.
sub DemoScene_OnPresenterStarted()
    print "ORYKSA_TV_DEMO presenter started"
end sub

sub DemoScene_OnPresenterEnded()
    print "ORYKSA_TV_DEMO presenter ended"
end sub

function DemoScene_Bool(v as dynamic) as string
    if OryksaTv_IsTrue(v) then return "true"
    return "false"
end function

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    if m.overlay.visible then
        if key = "back" then
            DemoScene_ClosePhone()
            return true
        end if
        if key = "options" and m.simulated then
            DemoScene_SimulatePhone()
            return true
        end if
        return false
    end if
    if key = "options" and m.simulated and m.panel <> invalid then
        DemoScene_SimulatePhone()
        return true
    end if
    ' Back on the home screen leaves the channel.
    return false
end function
