-- tpl_network.lua
-- Шаблон: TCP-клієнт. Відправляє рядки на комп'ютер при натисканні кнопок.
-- На ПК: `nc -lk 9000` або Python: `python -m asyncio` listener.

local HOST = "192.168.1.100"
local PORT = 9000

local fd     = nil
local net_st = "offline"
local log    = {}

local function push_log(line)
    table.insert(log, 1, line)
    if #log > 8 then table.remove(log) end
end

local function connect()
    if fd then pcall(net.close, fd) end
    local result, err = net.connect(HOST, PORT, 1000)
    if result then
        fd     = result
        net_st = "online"
        push_log("connected")
    else
        fd     = nil
        net_st = "offline: " .. (err or "?")
    end
end

local function send(msg)
    if not fd then connect() end
    if fd then
        local ok, err = pcall(net.send, fd, msg .. "\n")
        if not ok then
            fd     = nil
            net_st = "dropped"
            push_log("send err: " .. (err or "?"))
        else
            push_log(">> " .. msg)
        end
    end
end

function lilka.init()
    display.set_text_size(1)
    connect()
end

function lilka.update(delta)
    local s = controller.get_state()
    if s.a.justPressed      then send("btn:A")      end
    if s.b.justPressed      then send("btn:B")      end
    if s.start.justPressed  then connect()           end
    if s.up.justPressed     then
        if fd then pcall(net.close, fd) end
        util.exit()
    end
end

function lilka.draw()
    display.fill_screen(display.color565(5, 8, 12))

    display.set_cursor(4, 4)
    if net_st == "online" then
        display.set_text_color(display.color565(0, 220, 80))
    else
        display.set_text_color(display.color565(200, 60, 60))
    end
    display.print(net_st)

    display.set_text_color(display.color565(255, 255, 255))
    for i, line in ipairs(log) do
        display.set_cursor(4, 20 + (i - 1) * 14)
        display.print(line)
    end

    display.set_cursor(4, display.height - 12)
    display.set_text_color(display.color565(50, 50, 50))
    display.print("[A][B] send  [STA] reconnect  [UP] exit")

    display.queue_draw()
end
