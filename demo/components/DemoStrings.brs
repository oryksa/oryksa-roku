' The demo's own texts (the SDK pieces take theirs from the server: tv.texts).
' The same tables as the Flutter TV demo, plus the Roku buttons.

' The languages the demo cycles through ("Change the language" changes the whole screen and the
' voice). es-MX shows the server's rule: it answers with es-419.
function DemoLocales() as object
    return ["pt-BR", "pt-PT", "es-MX", "es-ES", "fr-FR", "de-DE", "en-US", "en-GB"]
end function

' The first language: the device's when it is one of the 8, otherwise English of the USA.
function DemoInitialLocale(deviceTag as dynamic) as string
    lang = OryksaTv_NormalizeLocale(deviceTag).Split("-")[0]
    known = {pt: 1, es: 1, fr: 1, de: 1, en: 1}
    if lang = "" or not known.DoesExist(lang) then return "en-US"
    t = OryksaTv_SimResolveLocale(deviceTag)
    if t = "es-419" then return "es-MX"
    return t
end function

' Every text the demo shows for [locale] (the same choice as the server: 8 tables, the rest English).
function DemoStrings(locale as dynamic) as object
    t = DemoTables()
    l = OryksaTv_SimResolveLocale(locale)
    if t.DoesExist(l) then return t[l]
    return t["en-US"]
end function

function DemoTables() as object
    t = {}
    t["pt-BR"] = {
        title: "Demonstração da ORYKSA para TV"
        language: "Idioma"
        language_name: "Português (Brasil)"
        phone_last: "Último texto do celular"
        presenter: "Ouvir a apresentadora"
        assistant: "Abrir o assistente"
        phone: "Falar pelo celular"
        change_language: "Mudar o idioma"
        subtitles: "Só legendas"
        simulated: "Demonstração simulada: não usa o servidor da ORYKSA"
        sim_phone: "Simulação: aperte * para o celular conectar e falar"
        sim_phone_text: "Como funciona?"
        welcome: "Olá! Eu sou a ORYKSA, sua apresentadora. Use as setas do controle e aperte OK."
        subtitles_line: "Esta fala aparece só em legendas, sem som."
    }
    t["pt-PT"] = {
        title: "Demonstração da ORYKSA para TV"
        language: "Língua"
        language_name: "Português (Portugal)"
        phone_last: "Último texto do telemóvel"
        presenter: "Ouvir a apresentadora"
        assistant: "Abrir o assistente"
        phone: "Falar pelo telemóvel"
        change_language: "Mudar a língua"
        subtitles: "Só legendas"
        simulated: "Demonstração simulada: não usa o servidor da ORYKSA"
        sim_phone: "Simulação: carrega em * para o telemóvel ligar e falar"
        sim_phone_text: "Como funciona?"
        welcome: "Olá! Sou a ORYKSA, a tua apresentadora. Usa as setas do comando e carrega em OK."
        subtitles_line: "Esta fala aparece só em legendas, sem som."
    }
    t["es-419"] = {
        title: "Demostración de ORYKSA para TV"
        language: "Idioma"
        language_name: "Español (Latinoamérica)"
        phone_last: "Último texto del celular"
        presenter: "Escuchar a la presentadora"
        assistant: "Abrir el asistente"
        phone: "Hablar por el celular"
        change_language: "Cambiar el idioma"
        subtitles: "Solo subtítulos"
        simulated: "Demostración simulada: no usa el servidor de ORYKSA"
        sim_phone: "Simulación: presiona * para que el celular se conecte y hable"
        sim_phone_text: "¿Cómo funciona?"
        welcome: "¡Hola! Soy ORYKSA, tu presentadora. Usa las flechas del control remoto y presiona OK."
        subtitles_line: "Esta frase solo aparece en subtítulos, sin sonido."
    }
    t["es-ES"] = {
        title: "Demostración de ORYKSA para TV"
        language: "Idioma"
        language_name: "Español (España)"
        phone_last: "Último texto del móvil"
        presenter: "Escuchar a la presentadora"
        assistant: "Abrir el asistente"
        phone: "Hablar por el móvil"
        change_language: "Cambiar el idioma"
        subtitles: "Solo subtítulos"
        simulated: "Demostración simulada: no usa el servidor de ORYKSA"
        sim_phone: "Simulación: pulsa * para que el móvil se conecte y hable"
        sim_phone_text: "¿Cómo funciona?"
        welcome: "¡Hola! Soy ORYKSA, tu presentadora. Usa las flechas del mando y pulsa OK."
        subtitles_line: "Esta frase solo aparece en subtítulos, sin sonido."
    }
    t["fr-FR"] = {
        title: "Démo ORYKSA pour la TV"
        language: "Langue"
        language_name: "Français"
        phone_last: "Dernier texte du téléphone"
        presenter: "Écouter la présentatrice"
        assistant: "Ouvrir l'assistant"
        phone: "Parler avec le téléphone"
        change_language: "Changer de langue"
        subtitles: "Sous-titres seuls"
        simulated: "Démo simulée : elle n'utilise pas le serveur ORYKSA"
        sim_phone: "Simulation : appuyez sur * pour que le téléphone se connecte et parle"
        sim_phone_text: "Comment ça marche ?"
        welcome: "Bonjour ! Je suis ORYKSA, votre présentatrice. Utilisez les flèches de la télécommande et appuyez sur OK."
        subtitles_line: "Cette phrase s'affiche seulement en sous-titres, sans son."
    }
    t["de-DE"] = {
        title: "ORYKSA-Demo für TV"
        language: "Sprache"
        language_name: "Deutsch"
        phone_last: "Letzter Text vom Handy"
        presenter: "Moderatorin anhören"
        assistant: "Assistent öffnen"
        phone: "Mit dem Handy sprechen"
        change_language: "Sprache ändern"
        subtitles: "Nur Untertitel"
        simulated: "Simulierte Demo: sie nutzt nicht den ORYKSA-Server"
        sim_phone: "Simulation: drücke *, damit sich das Handy verbindet und spricht"
        sim_phone_text: "Wie funktioniert das?"
        welcome: "Hallo! Ich bin ORYKSA, deine Moderatorin. Nutze die Pfeiltasten der Fernbedienung und drücke OK."
        subtitles_line: "Dieser Satz erscheint nur als Untertitel, ohne Ton."
    }
    t["en-US"] = {
        title: "ORYKSA for TV demo"
        language: "Language"
        language_name: "English (US)"
        phone_last: "Last text from the phone"
        presenter: "Hear the host"
        assistant: "Open the assistant"
        phone: "Talk on your phone"
        change_language: "Change the language"
        subtitles: "Subtitles only"
        simulated: "Simulated demo: it does not use the ORYKSA server"
        sim_phone: "Simulation: press * to make the phone connect and speak"
        sim_phone_text: "How does it work?"
        welcome: "Hi! I am ORYKSA, your host. Use the arrows on the remote and press OK."
        subtitles_line: "This line only shows as subtitles, with no sound."
    }
    t["en-GB"] = {
        title: "ORYKSA for TV demo"
        language: "Language"
        language_name: "English (UK)"
        phone_last: "Last text from the phone"
        presenter: "Hear the host"
        assistant: "Open the assistant"
        phone: "Talk on your phone"
        change_language: "Change the language"
        subtitles: "Subtitles only"
        simulated: "Simulated demo: it does not use the ORYKSA server"
        sim_phone: "Simulation: press * to make the phone connect and speak"
        sim_phone_text: "How does it work?"
        welcome: "Hello! I am ORYKSA, your host. Use the arrows on the remote and press OK."
        subtitles_line: "This line only shows as subtitles, with no sound."
    }
    return t
end function

' Words of one variant that must never show in the other (the owner's rule, 26/11/2026).
function DemoForbiddenWords() as object
    w = {}
    w["pt-BR"] = ["telemóvel", "telemovel", "ecrã", "comando", "carrega", "utilizador", "tua", "teu"]
    w["pt-PT"] = ["celular", "tela", "controle", "você", "aperte", "usuário"]
    w["es-419"] = ["móvil", "mando", "pulsa", "vosotros"]
    w["es-ES"] = ["celular", "control remoto", "presiona"]
    return w
end function
