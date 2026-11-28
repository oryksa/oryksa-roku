' ORYKSA TV SDK: one HTTPS job on a Task thread.
' job: {kind: "config" | "chat" | "ai" | "unpair", ...}. result: {kind, id, ok, error, ...}.

sub init()
    m.top.functionName = "OryksaTvTask_Main"
end sub

sub OryksaTvTask_Main()
    m.port = CreateObject("roMessagePort")
    m.top.observeField("cancel", m.port)
    hooks = {port: m.port, onMessage: OryksaTvTask_HookMessage, onTick: OryksaTvTask_HookTick}
    job = OryksaTv_Map(m.top.job)
    tv = m.top.tv
    kind = OryksaTv_ToStr(job.kind)
    res = {kind: kind, id: OryksaTv_ToStr(job.id), ok: false, cancelled: false}
    if tv = invalid then
        res.error = OryksaTv_Error(0, "no_tv", "The task has no tv node.")
    else if kind = "config" then
        r = OryksaTvHttp_Config(tv, OryksaTv_IsTrue(job.refresh), hooks)
        res.ok = OryksaTv_IsAA(r.config)
        if res.ok then res.config = r.config
        if OryksaTv_IsAA(r.error) then res.error = r.error
        res.cancelled = r.cancelled
    else if kind = "chat" then
        res.Append(OryksaTvTask_Chat(tv, job, hooks))
    else if kind = "ai" then
        body = OryksaTv_AiBody(job.instructions, job.input, job.schema, tv.platform)
        if body = invalid then
            res.error = OryksaTv_Error(0, "bad_request", "ai() needs instructions or input.")
        else
            r = OryksaTvHttp_Json(tv, "POST", "/client/ai", body, hooks)
            res.cancelled = r.cancelled
            if r.ok then
                a = OryksaTv_ParseAiResult(r.json)
                res.ok = true
                res.text = a.text
                if OryksaTv_IsAA(a.json) then res.json = a.json
                res.interactionsSpent = a.interactionsSpent
                if not OryksaTv_IsNone(a.interactionsRemaining) then res.interactionsRemaining = a.interactionsRemaining
            else if OryksaTv_IsAA(r.error) then
                res.error = r.error
            end if
        end if
    else if kind = "unpair" then
        r = OryksaTvHttp_Json(tv, "DELETE", OryksaTv_PairPath(OryksaTv_ToStr(job.pairId)), invalid, hooks)
        res.ok = r.ok
        if OryksaTv_IsAA(r.error) then res.error = r.error
    else
        res.error = OryksaTv_Error(0, "bad_request", "Unknown job " + kind + ".")
    end if
    m.top.result = res
end sub

function OryksaTvTask_HookMessage(msg as dynamic) as boolean
    if type(msg) = "roSGNodeEvent" then
        if msg.getField() = "cancel" then return true
    end if
    return false
end function

function OryksaTvTask_HookTick() as boolean
    return false
end function

' The assistant panel's message: POST /client/chat, and when the AI needs a few more seconds
' (pending) the messages until her reply (up to 40 s). {ok, status, reply, speech, error}.
function OryksaTvTask_Chat(tv as object, job as object, hooks as object) as object
    message = OryksaTv_ToStr(job.message).Trim()
    body = OryksaTv_ChatBody(message, tv.platform, OryksaTv_ChatLang(tv.locale), OryksaTv_IsTrue(job.voice), job.appContext)
    r = OryksaTvHttp_Json(tv, "POST", "/client/chat", body, hooks)
    if r.cancelled then return {ok: false, cancelled: true}
    if not r.ok then return {ok: false, error: r.error}
    rep = OryksaTv_ParseReply(r.json)
    if rep.status <> "pending" then return {ok: true, status: rep.status, reply: rep.reply, speech: rep.speech}
    clock = CreateObject("roTimespan")
    while clock.TotalMilliseconds() < 40000
        if OryksaTvHttp_Sleep(500, hooks) then return {ok: false, cancelled: true}
        h = OryksaTvHttp_Json(tv, "GET", "/client/messages", invalid, hooks)
        if h.cancelled then return {ok: false, cancelled: true}
        if h.ok then
            last = OryksaTv_LastAssistantMessage(h.json)
            if last.found then return {ok: true, status: "replied", reply: last.text, speech: ""}
        end if
    end while
    return {ok: true, status: rep.status, reply: rep.reply, speech: rep.speech}
end function
