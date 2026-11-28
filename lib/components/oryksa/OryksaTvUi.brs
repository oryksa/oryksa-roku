' ORYKSA TV SDK for Roku: drawing helpers for the render thread (fonts, sizes, colours, focus).
' Sizes are given in pixels of a 1080p screen and scaled by `unit`, so they look the same on a
' channel that runs in 1280x720.

' The scale of a [w] x [h] screen against 1920x1080.
function OryksaTvUi_Unit(w as dynamic, h as dynamic) as float
    ww = 1920.0
    hh = 1080.0
    if OryksaTv_IsNum(w) then ww = w
    if OryksaTv_IsNum(h) then hh = h
    s = hh
    if ww * 9 / 16 < s then s = ww * 9 / 16
    if s <= 0 then return 1.0
    return s / 1080
end function

' Gives [label] the system font (bold or regular) at [size] pixels: the system font by its name,
' then the size of the label's own Font node changed.
sub OryksaTvUi_SetFont(label as object, size as float, bold as boolean)
    if bold then
        label.font = "font:MediumBoldSystemFont"
    else
        label.font = "font:MediumSystemFont"
    end if
    f = label.font
    if f <> invalid then f.size = Int(size + 0.5)
end sub

' A new Label child of [parent] with a font of [size] pixels.
function OryksaTvUi_Label(parent as object, size as float, bold as boolean) as object
    l = parent.createChild("Label")
    OryksaTvUi_SetFont(l, size, bold)
    return l
end function

' [color] (an integer or "0xRRGGBBAA") with the alpha byte [alpha] (0..255).
function OryksaTvUi_WithAlpha(color as dynamic, alpha as integer) as dynamic
    if OryksaTv_IsStr(color) then
        s = color
        if Left(LCase(s), 2) = "0x" and Len(s) >= 8 then
            digits = "0123456789ABCDEF"
            return Left(s, 8) + Mid(digits, (alpha \ 16) + 1, 1) + Mid(digits, (alpha mod 16) + 1, 1)
        end if
        return color
    end if
    if OryksaTv_IsNum(color) then return (color and &hFFFFFF00) or alpha
    return color
end function

' The configuration the pieces draw with: the server's (tv.config), or the fallback.
function OryksaTvUi_Config(tv as dynamic) as object
    if tv <> invalid then
        c = tv.config
        if OryksaTv_IsAA(c) then
            if c.DoesExist("locale") then return c
        end if
        return OryksaTv_FallbackConfig(tv.locale)
    end if
    return OryksaTv_FallbackConfig("")
end function

' The node that has the focus now, under [root] (the Scene), or invalid.
function OryksaTvUi_FocusLeaf(root as dynamic) as dynamic
    if root = invalid then return invalid
    n = root
    for i = 0 to 64
        c = n.focusedChild
        if c = invalid then
            if n.hasFocus() then return n
            return invalid
        end if
        if c.isSameNode(n) then return n
        n = c
    end for
    return n
end function

' The width the text of [label] takes (its bounding box), or an estimate.
function OryksaTvUi_TextWidth(label as object, size as float) as float
    r = label.boundingRect()
    if OryksaTv_IsAA(r) then
        if OryksaTv_IsNum(r.width) then
            if r.width > 0 then return r.width
        end if
    end if
    return Len(label.text) * size * 0.55
end function

' The height the text of [label] takes, or an estimate of [lines] lines.
function OryksaTvUi_TextHeight(label as object, size as float, lines as integer) as float
    r = label.boundingRect()
    if OryksaTv_IsAA(r) then
        if OryksaTv_IsNum(r.height) then
            if r.height > 0 then return r.height
        end if
    end if
    return lines * size * 1.3
end function
