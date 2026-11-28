' ORYKSA TV SDK: a row of big buttons for the remote (render thread).

sub init()
    m.strip = m.top.createChild("Group")
    m.items = []
    m.scroll = 0
    m.top.observeField("focusedChild", "OryksaTvButtonRow_Paint")
end sub

sub OryksaTvButtonRow_Build()
    m.strip.removeChildrenIndex(m.strip.getChildCount(), 0)
    m.items = []
    u = m.top.unit
    if u <= 0 then u = 1
    size = 28 * u
    padX = 32 * u
    padY = 16 * u
    ringW = 5 * u
    h = size * 1.4 + 2 * padY
    x = 0
    labels = OryksaTv_List(m.top.labels)
    for each text in labels
        g = m.strip.createChild("Group")
        ring = g.createChild("Rectangle")
        bg = g.createChild("Rectangle")
        lbl = OryksaTvUi_Label(g, size, true)
        lbl.text = OryksaTv_ToStr(text)
        ' The label keeps its own width (0: as wide as its text), so the text is never cut
        ' when the measure is a little short; 10 % more room for the bold letters.
        tw = OryksaTvUi_TextWidth(lbl, size) * 1.1
        maxW = 560 * u
        if tw > maxW then
            tw = maxW
            lbl.width = maxW
        end if
        w = tw + 2 * padX
        lbl.height = h - 2 * padY
        lbl.vertAlign = "center"
        lbl.translation = [padX + tw * 0.04, padY]
        bg.width = w
        bg.height = h
        ring.width = w + 2 * ringW
        ring.height = h + 2 * ringW
        ring.translation = [-ringW, -ringW]
        g.translation = [x, 0]
        g.scaleRotateCenter = [w / 2, h / 2]
        m.items.Push({group: g, ring: ring, bg: bg, label: lbl, x: x, w: w})
        x = x + w + 20 * u
    end for
    m.top.rowHeight = h
    m.top.clippingRect = [-20 * u, -20 * u, m.top.viewportWidth + 40 * u, h + 40 * u]
    if m.top.focusIndex >= m.items.Count() then m.top.focusIndex = 0
    OryksaTvButtonRow_Paint()
end sub

sub OryksaTvButtonRow_Paint()
    n = m.items.Count()
    if n = 0 then return
    i = m.top.focusIndex
    if i < 0 then i = 0
    if i >= n then i = n - 1
    focused = m.top.hasFocus()
    for k = 0 to n - 1
        it = m.items[k]
        on = focused and k = i
        it.ring.visible = on
        it.ring.color = m.top.focusColor
        if on then
            it.bg.color = m.top.accent
            it.group.scale = [1.08, 1.08]
        else
            it.bg.color = m.top.surface
            it.group.scale = [1.0, 1.0]
        end if
        it.label.color = m.top.textColor
    end for
    ' Scroll so the focused button is in view.
    vw = m.top.viewportWidth
    it = m.items[i]
    if it.x - m.scroll < 0 then m.scroll = it.x
    if it.x + it.w - m.scroll > vw then m.scroll = it.x + it.w - vw
    if m.scroll < 0 then m.scroll = 0
    m.strip.translation = [-m.scroll, 0]
end sub

function onKeyEvent(key as string, press as boolean) as boolean
    if not press then return false
    n = m.items.Count()
    if n = 0 then return false
    if key = "left" then
        if m.top.focusIndex > 0 then m.top.focusIndex = m.top.focusIndex - 1
        return true
    else if key = "right" then
        if m.top.focusIndex < n - 1 then m.top.focusIndex = m.top.focusIndex + 1
        return true
    else if key = "OK" then
        m.top.selected = m.top.focusIndex
        return true
    end if
    return false
end function
