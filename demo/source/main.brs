' ORYKSA TV SDK demo, a TEST channel for Roku.
'
' Without a chat token it runs on the SIMULATED server: nothing it shows proves the ORYKSA
' server. With one (config.local.json, put in the zip by `npm run package` from the
' ORYKSA_CHAT_TOKEN environment variable, never committed) it uses the real server through a
' public session (no secret key).

sub Main(args as dynamic)
    screen = CreateObject("roSGScreen")
    port = CreateObject("roMessagePort")
    screen.SetMessagePort(port)
    scene = screen.CreateScene("DemoScene")
    screen.Show()
    while true
        msg = wait(0, port)
        if type(msg) = "roSGScreenEvent" then
            if msg.IsScreenClosed() then return
        end if
    end while
end sub
