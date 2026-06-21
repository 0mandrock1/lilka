-- nc_receiver.lua  v1.2
-- TCP-приймач: отримує Lua-файли по WiFi -> зберігає в /apps/
-- ПК: python serialTerminal/_push_lua_nc.py apps/myapp.lua
-- Порт: 9988   [UP] вихід  [B] перезапуск

local PORT     = 9988
local APPS_DIR = "/apps/"

local W  = display.width
local H  = display.height

-- state machine
local state  = "init"
local srv    = nil
local cli    = nil
local buf    = ""
local ip     = "?"

-- blinking dot
local blinkDot = false
local blinkT   = 0

-- auto-restart timer (after done/error)
local autoT = 0
local AUTO_S = 2.5          -- секунд до авто-рестарту

-- terminal log: { text, col }
local LOG = {}
local LOG_MAX = 11

local function addLog(text, r, g, b)
    LOG[#LOG + 1] = {
        text = text,
        col  = display.color565(r or 140, g or 140, b or 140)
    }
    if #LOG > LOG_MAX then table.remove(LOG, 1) end
end

local function startListen()
    state = "listen"
    buf   = ""
    autoT = 0
    if cli then pcall(net.close, cli); cli = nil end
    if srv then pcall(net.close, srv); srv = nil end
    srv = net.listen(PORT, 1)
    if not srv then
        addLog("ERR: net.listen", 220, 60, 60)
        state = "error"
    else
        addLog("LISTEN :" .. PORT, 100, 180, 255)
    end
end

function lilka.init()
    display.set_text_size(1)
    ip = wifi.get_local_ip() or "?"
    addLog("nc_receiver  v1.2", 80, 130, 200)
    addLog("IP: " .. ip,        50,  70,  90)
    startListen()
end

function lilka.update(delta)
    local s = controller.get_state()

    if s.up.justPressed then
        if cli then pcall(net.close, cli) end
        if srv then pcall(net.close, srv) end
        util.exit()
        return
    end

    if s.b.justPressed and (state == "done" or state == "error") then
        addLog("-- manual restart --", 50, 50, 80)
        startListen()
        return
    end

    -- blink timer
    blinkT = blinkT + delta
    if blinkT >= 0.5 then
        blinkT   = blinkT - 0.5
        blinkDot = not blinkDot
    end

    if state == "listen" then
        local c = net.accept(srv, 10)    -- 10 ms quasi-nonblocking
        if c then
            cli   = c
            buf   = ""
            state = "recv"
            pcall(net.close, srv); srv = nil
            addLog("connected!", 0, 220, 120)
        end

    elseif state == "recv" then
        local chunk = net.receive(cli, 512, 80)
        if chunk and #chunk > 0 then
            buf = buf .. chunk
            addLog("rx " .. #buf .. " b", 0, 160, 200)
        else
            -- EOF or timeout -> parse buffer
            local nl = string.find(buf, "\n")
            if not nl then
                pcall(net.send, cli, "ERR: no filename\n")
                net.close(cli); cli = nil
                addLog("ERR: no filename", 220, 60, 60)
                state = "error"
                return
            end

            local fname   = string.gsub(string.sub(buf, 1, nl - 1), "\r", "")
            local content = string.sub(buf, nl + 1)
            local fpath   = APPS_DIR .. fname

            local fh = io.open(fpath, "w")
            if not fh then
                pcall(net.send, cli, "ERR: write failed\n")
                net.close(cli); cli = nil
                addLog("ERR: open " .. fpath, 220, 60, 60)
                state = "error"
                return
            end

            fh:write(content)
            fh:close()
            pcall(net.send, cli, "OK " .. #content .. "\n")
            net.close(cli); cli = nil

            addLog("OK  " .. fname, 0, 220, 80)
            addLog("    " .. #content .. " bytes", 0, 150, 60)
            state = "done"
            autoT = 0
        end

    elseif state == "done" or state == "error" then
        autoT = autoT + delta
        if autoT >= AUTO_S then
            autoT = 0
            addLog("-- auto restart --", 50, 50, 80)
            startListen()
        end
    end
end

function lilka.draw()
    display.fill_screen(display.color565(5, 8, 15))

    -- header bar
    display.fill_rect(0, 0, W, 22, display.color565(10, 16, 28))

    display.set_text_size(1)
    display.set_cursor(4, 4)
    display.set_text_color(display.color565(100, 180, 255))
    display.print("NC RECV  :" .. PORT)

    -- status dot (top-right)
    local dot
    if state == "listen" then
        dot = blinkDot and display.color565(200,200,0) or display.color565(50,50,0)
    elseif state == "recv" then
        dot = blinkDot and display.color565(0,220,255) or display.color565(0,60,80)
    elseif state == "done" then
        dot = display.color565(0, 220, 80)
    else
        dot = display.color565(220, 60, 60)
    end
    display.fill_circle(W - 10, 11, 5, dot)

    -- IP line
    display.set_cursor(4, 14)
    display.set_text_color(display.color565(35, 55, 75))
    display.print(ip)

    -- divider
    display.fill_rect(0, 22, W, 1, display.color565(18, 28, 44))

    -- terminal log
    local LY    = 26
    local LH    = 12
    for i = 1, #LOG do
        display.set_cursor(3, LY + (i - 1) * LH)
        display.set_text_color(LOG[i].col)
        display.print(LOG[i].text)
    end

    -- auto-restart progress bar (only in done/error)
    if (state == "done" or state == "error") and AUTO_S > 0 then
        local prog  = autoT / AUTO_S
        if prog < 0 then prog = 0 end
        if prog > 1 then prog = 1 end
        local barW = math.floor(W * prog)
        local barC = state == "done" and display.color565(0,80,30) or display.color565(80,20,20)
        display.fill_rect(0, H - 15, barW, 2, barC)
    end

    -- footer
    display.fill_rect(0, H - 12, W, 12, display.color565(8, 12, 20))
    display.set_cursor(3, H - 9)
    display.set_text_color(display.color565(30, 45, 60))
    display.print("[UP]exit  [B]restart")

    display.queue_draw()
end
