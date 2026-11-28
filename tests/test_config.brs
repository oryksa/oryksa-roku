' Tests: S2, the TV configuration, its texts and the panel buttons.

function T_AgentJson() as object
    return ParseJson("{""name"":""ORYKSA"",""avatar"":""https://oryksa.com/assets/img/avatar_official_oryksa.png"",""tv"":{""locale"":""pt-BR"",""voice_rev"":""v7f3a"",""presenter"":{""name"":""ORYKSA"",""avatar"":""https://oryksa.com/a.png""},""texts"":{""assistant_title"":""Fale com a ORYKSA"",""assistant_hint"":""Escolha uma pergunta ou fale pelo celular"",""you"":""Você"",""thinking"":""Pensando…"",""pair_title"":""Fale pelo celular"",""pair_step_scan"":""Aponte a câmera do celular para o código"",""pair_step_code"":""Ou abra {url} e digite {code}"",""pair_waiting"":""Esperando o celular…"",""pair_connected"":""Celular conectado"",""pair_expired"":""O código expirou"",""listening"":""Ouvindo…"",""phone_left"":""O celular desconectou"",""open_on_phone"":""Abra no celular"",""retry"":""Tentar de novo"",""close"":""Fechar"",""error"":""Não deu certo. Tente de novo."",""type_message"":""Digitar uma mensagem"",""send"":""Enviar""},""suggestions"":[""Como funciona?"",""O que você pode fazer?"",""  ""],""actions"":[{""id"":""phone_voice"",""kind"":""phone_voice"",""label"":""Falar pelo celular""},{""id"":""help"",""kind"":""message"",""label"":""Ajuda"",""message"":""Preciso de ajuda""},{""kind"":""hologram"",""label"":""X""},{""kind"":""message"",""label"":""Sem mensagem""},{""kind"":""close"",""label"":""  ""}],""rules"":{""phone_voice"":true,""tv_mic"":""auto"",""speak_replies"":true,""presenter_max_chars"":600}}}")
end function

sub Tests_Config()
    T_Begin("reads the whole tv block of the contract")
    c = OryksaTv_ParseConfig(T_AgentJson(), "pt_BR")
    T_Eq(c.locale, "pt-BR", "the locale the server chose")
    T_Eq(c.voiceRev, "v7f3a", "voice_rev")
    T_Eq(c.presenterName, "ORYKSA", "presenter name")
    T_Eq(c.presenterAvatar, "https://oryksa.com/a.png", "presenter avatar")
    T_Eq(c.texts.Count(), 18, "the 18 texts")
    T_Eq(c.suggestions, ["Como funciona?", "O que você pode fazer?"], "suggestions (blank dropped)")
    T_Eq(c.actions.Count(), 2, "unknown kinds, empty labels and messages without a message are dropped")
    T_Eq(c.actions[0].kind, "phone_voice", "phone button")
    T_Eq(c.actions[1].message, "Preciso de ajuda", "message button")
    T_Eq(c.rules.presenterMaxChars, 600, "limit")
    T_Ok(c.rules.phoneVoice and c.rules.speakReplies, "rules")
    T_Eq(c.rules.tvMic, "auto", "tv_mic")
    T_Ok(c.fromServer, "from the server")
    T_Eq(OryksaTv_Text(c, "pair_step_code", {url: "oryksa.com/tv", code: "K7Q2MZ"}), "Ou abra oryksa.com/tv e digite K7Q2MZ", "placeholders")
    T_Eq(OryksaTv_Text(c, "assistant_title", invalid), "Fale com a ORYKSA", "the server's text")

    T_Begin("an older server without tv block still works, with the English fallback")
    c = OryksaTv_ParseConfig({name: "Loja", avatar: "https://x/y.png"}, "fr_ca")
    T_Ok(not c.fromServer, "not from the server")
    T_Eq(c.locale, "fr-CA", "the asked locale")
    T_Eq(c.voiceRev, "", "no revision")
    T_Eq(c.presenterName, "Loja", "name from the agent")
    T_Eq(c.presenterAvatar, "https://x/y.png", "avatar from the agent")
    T_Eq(OryksaTv_Text(c, "send", invalid), "Send", "fallback text")
    T_Eq(OryksaTv_Text(c, "no_such_key", invalid), "no_such_key", "unknown key")
    c = OryksaTv_ParseConfig(invalid, "")
    T_Eq(c.presenterName, "ORYKSA", "nothing at all")
    T_Eq(c.presenterAvatar, OryksaTv_DefaultAvatar(), "default avatar")

    T_Begin("rules: defaults and limits")
    r = OryksaTv_ParseRules({phone_voice: false, tv_mic: "off", speak_replies: false, presenter_max_chars: 300})
    T_Eq(r, {phoneVoice: false, tvMic: "off", speakReplies: false, presenterMaxChars: 300}, "all given")
    T_Eq(OryksaTv_ParseRules({presenter_max_chars: 20}).presenterMaxChars, 600, "under 40: 600")
    T_Eq(OryksaTv_ParseRules({presenter_max_chars: "300"}).presenterMaxChars, 300, "a number as text")
    T_Eq(OryksaTv_ParseRules(invalid), {phoneVoice: true, tvMic: "auto", speakReplies: true, presenterMaxChars: 600}, "defaults")
    T_Eq(OryksaTv_ParseRules({tv_mic: "maybe"}).tvMic, "auto", "unknown tv_mic")

    T_Begin("actions: the id defaults to the label")
    a = OryksaTv_ParseAction({kind: "close", label: " Sair "})
    T_Eq(a, {id: "Sair", kind: "close", label: "Sair", message: ""}, "close")
    T_Eq(OryksaTv_ParseAction("x"), invalid, "not an object")

    T_Begin("the fallback configuration keeps the pieces working")
    f = OryksaTv_FallbackConfig("de_de")
    T_Eq(f.locale, "de-DE", "locale")
    T_Ok(not f.fromServer, "not from the server")
    T_Eq(f.rules.presenterMaxChars, 600, "limit")

    T_Begin("the assistant buttons: suggestions, the server's buttons, type, close")
    c = OryksaTv_ParseConfig(T_AgentJson(), "pt-BR")
    btn = OryksaTv_AssistantButtons(c)
    labels = []
    kinds = []
    for each x in btn
        labels.Push(x.label)
        kinds.Push(x.kind)
    end for
    T_Eq(labels, ["Como funciona?", "O que você pode fazer?", "Falar pelo celular", "Ajuda", "Digitar uma mensagem", "Fechar"], "labels in order")
    T_Eq(kinds, ["message", "message", "phone_voice", "message", "type", "close"], "kinds")
    T_Eq(btn[3].message, "Preciso de ajuda", "message of a server button")
    c.rules.phoneVoice = false
    btn = OryksaTv_AssistantButtons(c)
    T_Eq(btn.Count(), 5, "no phone button when rules.phone_voice is false")
    btn = OryksaTv_AssistantButtons(OryksaTv_FallbackConfig("en"))
    T_Eq(btn.Count(), 2, "fallback: type and close")
    T_Eq(btn[0].label, "Type a message", "fallback label")
end sub
