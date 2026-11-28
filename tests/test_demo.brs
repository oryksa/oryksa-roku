' Tests: the demo's own texts (8 tables, never mixing the variants of one language).

sub Tests_Demo()
    T_Begin("the demo's first language is the device's when it is one of the 8")
    T_Eq(DemoInitialLocale("pt_BR"), "pt-BR", "pt-BR")
    T_Eq(DemoInitialLocale("es_MX"), "es-MX", "es-MX stays es-MX (the server answers es-419)")
    T_Eq(DemoInitialLocale("fr_CA"), "fr-FR", "fr-CA")
    T_Eq(DemoInitialLocale("ja_JP"), "en-US", "other languages")
    T_Eq(DemoInitialLocale(""), "en-US", "nothing")

    T_Begin("every table has every key, and the button labels")
    keys = DemoTables()["en-US"].Keys()
    for each l in DemoLocales()
        s = DemoStrings(l)
        for each k in keys
            T_Ok(OryksaTv_HasText(s[k]), l + " has " + k)
        end for
    end for
    T_Eq(DemoStrings("en-US").presenter, "Hear the host", "Hear the host")
    T_Eq(DemoStrings("en-US").subtitles, "Subtitles only", "Subtitles only")

    T_Begin("the variants of one language never mix (owner, 26/11/2026)")
    forbidden = DemoForbiddenWords()
    r = CreateObject("roRegex", "[^a-záàâãéêíóôõúüçñ]+", "i")
    for each l in forbidden
        s = DemoTables()[l]
        words = {}
        for each k in s
            for each w in r.Split(LCase(s[k]))
                if w <> "" then words[w] = 1
            end for
            whole = " " + r.ReplaceAll(LCase(s[k]), " ") + " "
            for each bad in forbidden[l]
                if Instr(1, bad, " ") > 0 then T_Ok(Instr(1, whole, " " + bad + " ") = 0, l + "." + k + " has no """ + bad + """")
            end for
        end for
        for each bad in forbidden[l]
            if Instr(1, bad, " ") = 0 then T_Ok(not words.DoesExist(bad), l + " has no """ + bad + """")
        end for
    end for
end sub
