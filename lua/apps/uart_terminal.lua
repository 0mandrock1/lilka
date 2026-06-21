-- uart_terminal.lua  ·  UART-термінал з WiFi TCP-сервером (telnet-ввід)
-- KeiraOS / Lilka, дисплей 240×280
--
-- Режими вводу:
--   1. On-screen keyboard  (кнопки консолі)
--   2. WiFi TCP-сервер на порту TCP_PORT — підключитись: nc <ip> 4444
--      Усе надіслане по TCP дублюється в UART і виводиться на екран.
--      BLE відсутній у Lua API → статус "BLE n/a" у хедері.
--
-- UART-модуль:
--   serial API задокументований у KeiraOS без деталей (лише назва модуля).
--   TODO: уточнити сигнатуру serial.begin / serial.read / serial.write
--         коли з'явиться офіційна документація або вихідники lualilka_serial.cpp
--   Поки що всі serial-виклики обгорнуті в pcall — краш не відбудеться,
--   але UART-вивід просто буде відсутній.
--
-- Кнопки:
--   UP/DOWN   — прокрутка консолі / навігація по history
--   A         — відкрити on-screen keyboard → ввести команду
--   B         — backspace в полі вводу (якщо воно активне)
--   START     — надіслати поточну команду (UART + TCP-broadcast)
--   SELECT    — вийти з застосунку

-- ── Конфігурація ──────────────────────────────────────────────────────────

local WIFI_SSID = "YOUR_SSID"       -- замін на реальні дані
local WIFI_PASS = "YOUR_PASSWORD"
local TCP_PORT  = 4444              -- telnet: nc <ip> 4444
local UART_BAUD = 115200            -- TODO: передати в serial.begin()

-- UART-пін (expansion connector):
-- P3=GPIO48, P4=GPIO47 — зазвичай UART TX/RX на expansion header.
-- TODO: перевірити конкретну ревізію плати й serial.begin(baud, tx_pin, rx_pin)
local UART_TX   = 48
local UART_RX   = 47

-- ── Кольорова палітра ────────────────────────────────────────────────────

local W, H = display.width, display.height  -- 240, 280

local C = {
    bg        = display.color565(8,  10, 16),
    hdr_bg    = display.color565(14, 16, 28),
    ftr_bg    = display.color565(12, 14, 24),
    border    = display.color565(40, 44, 68),
    txt       = display.color565(170, 180, 200),
    txt_dim   = display.color565(60,  65,  90),
    ok        = display.color565(0,   210, 100),
    warn      = display.color565(220, 160, 0),
    err       = display.color565(200, 60,  60),
    input_bg  = display.color565(18,  20, 34),
    input_txt = display.color565(220, 230, 255),
    cursor    = display.color565(255, 200, 0),
    prompt    = display.color565(80,  200, 255),
    tcp_rx    = display.color565(80,  255, 180),
    uart_rx   = display.color565(255, 200, 80),
    sent      = display.color565(140, 140, 255),
    ble_na    = display.color565(80,  80,  100),
}

-- ── Layout ────────────────────────────────────────────────────────────────

local HDR_H  = 22   -- заголовок: статус WiFi / TCP / BLE
local FTR_H  = 38   -- поле вводу + хінт
local CON_H  = H - HDR_H - FTR_H  -- 220px — консоль
local LINE_H = 10   -- висота рядка (text_size 1 → ~8px + 2px)
local MAX_LINES = math.floor(CON_H / LINE_H)  -- ~22 рядки
local CON_Y  = HDR_H
local FTR_Y  = H - FTR_H

-- ── Стан ─────────────────────────────────────────────────────────────────

-- Консоль: кільцевий буфер рядків
local console    = {}    -- {text, color}
local con_scroll = 0     -- скільки рядків "прокручено" знизу вгору

-- History команд
local history    = {}    -- список надісланих команд (рядки)
local hist_idx   = 0     -- 0 = новий ввід; >0 = навігація по history
local MAX_HIST   = 50

-- Поле вводу
local input_text = ""
local MAX_INPUT  = 60

-- TCP-сервер
local srv_fd     = nil
local clients    = {}    -- список fd активних TCP-клієнтів
local tcp_st     = "off"
local wifi_st    = "off"
local local_ip   = ""

-- Serial (UART)
local uart_ok    = false

-- Dirty-прапори для rendering
local dirty_hdr  = true
local dirty_con  = true
local dirty_ftr  = true
local first_draw = true

-- Таймери
local t_total    = 0.0
local t_reconnect = 0.0
local RECONNECT_INTERVAL = 15.0

-- Keyboard overlay (on-screen keyboard)
local kbd_active = false
local kbd_cr     = 0
local kbd_cc     = 0

-- ── Keyboard layout (inline, щоб не залежати від /apps/keyboard.lua) ─────

local KEYS = {
    {"1","2","3","4","5","6","7","8","9","0"},
    {"Q","W","E","R","T","Y","U","I","O","P"},
    {"A","S","D","F","G","H","J","K","L",";"},
    {"Z","X","C","V","B","N","M",",",".","/"},
}
local SPEC = {
    {label="SPC", span=3, action="sp"},
    {label="DEL", span=2, action="del"},
    {label="-",   span=1, action="dash"},
    {label="_",   span=1, action="us"},
    {label="OK",  span=2, action="ok"},
    {label="ESC", span=1, action="esc"},
}
local SPEC_MAP = {}
do
    local col = 0
    for i, s in ipairs(SPEC) do
        for _ = 1, s.span do SPEC_MAP[col] = i; col = col + 1 end
    end
end

local KBD_ROWS  = 5
local KBD_Y_OFF = 80   -- клавіатура займає нижні 200px екрану
local KW = W // 10     -- 24
local KH = (H - KBD_Y_OFF) // KBD_ROWS  -- ~40px

local C_KEY    = display.color565(38, 40, 58)
local C_SEL    = display.color565(70, 110, 220)
local C_KTX    = display.color565(180, 185, 210)
local C_STX    = display.color565(255, 255, 255)
local C_SP_BG  = display.color565(30,  55, 95)
local C_SP_SEL = display.color565(80, 150, 255)

-- ── Утиліти ───────────────────────────────────────────────────────────────

local function con_push(text, color)
    table.insert(console, {text = text, color = color or C.txt})
    -- обрізати до 200 рядків у пам'яті
    if #console > 200 then table.remove(console, 1) end
    con_scroll = 0   -- прокрутити донизу
    dirty_con  = true
end

local function hist_push(cmd)
    if cmd == "" then return end
    -- не дублювати останню
    if #history > 0 and history[#history] == cmd then return end
    table.insert(history, cmd)
    if #history > MAX_HIST then table.remove(history, 1) end
end

-- ── UART (serial) — повністю обгорнуто в pcall ───────────────────────────

local function uart_init()
    -- TODO: уточнити API. Варіанти що можуть бути в lualilka_serial.cpp:
    --   serial.begin(baud)
    --   serial.begin(baud, tx_pin, rx_pin)
    --   serial.setup(baud, tx_pin, rx_pin)
    -- Зараз пробуємо найімовірніший варіант:
    local ok, err = pcall(function()
        serial.begin(UART_BAUD, UART_TX, UART_RX)
    end)
    if not ok then
        -- Другий варіант без пінів:
        ok, err = pcall(function() serial.begin(UART_BAUD) end)
    end
    uart_ok = ok
    if ok then
        con_push("[UART] init OK " .. UART_BAUD .. " baud", C.ok)
    else
        con_push("[UART] unavail: " .. tostring(err), C.warn)
        con_push("[UART] TODO: перевір serial API у KeiraOS", C.txt_dim)
    end
end

local function uart_send(data)
    if not uart_ok then return end
    local ok, err = pcall(serial.write, data .. "\r\n")
    if not ok then
        uart_ok = false
        con_push("[UART] write err: " .. tostring(err), C.err)
    end
end

local function uart_read_pending()
    -- TODO: API може бути:
    --   serial.available()  → кількість байт
    --   serial.read([n])    → рядок або nil
    --   serial.readline()   → рядок до \n або nil
    if not uart_ok then return end
    local ok, data = pcall(function()
        local avail = serial.available and serial.available() or 0
        if avail and avail > 0 then
            return serial.read(avail)
        end
        return nil
    end)
    if ok and data and data ~= "" then
        -- розбити на рядки по \n
        for line in (data .. "\n"):gmatch("([^\n]*)\n") do
            if line ~= "" then
                con_push("[RX] " .. line, C.uart_rx)
            end
        end
    end
end

-- ── WiFi + TCP-сервер ──────────────────────────────────────────────────────

local function wifi_init()
    con_push("[WiFi] connecting...", C.txt_dim)
    local ok, err = pcall(wifi.connect, WIFI_SSID, WIFI_PASS)
    if not ok then
        wifi_st  = "err"
        con_push("[WiFi] error: " .. tostring(err), C.err)
        dirty_hdr = true
        return
    end
    wifi_st = "wait"
    dirty_hdr = true
end

local function wifi_check()
    -- wifi.get_status() — рядок або число залежно від збірки
    local st = pcall(function() return wifi.get_status() end)
    local ip = ""
    local ok_ip, v = pcall(wifi.get_local_ip)
    if ok_ip and v and v ~= "0.0.0.0" and v ~= "" then
        ip = v
    end
    return ip
end

local function tcp_start()
    if srv_fd then return end
    local ok, v = pcall(net.listen, TCP_PORT, 4)
    if ok and v then
        srv_fd  = v
        tcp_st  = "listen"
        con_push("[TCP] server :" .. TCP_PORT, C.ok)
        local ok2, ip = pcall(wifi.get_local_ip)
        if ok2 and ip and ip ~= "0.0.0.0" then
            local_ip = ip
            con_push("[TCP] telnet " .. ip .. " " .. TCP_PORT, C.ok)
        end
        dirty_hdr = true
    else
        tcp_st = "err"
        con_push("[TCP] listen err: " .. tostring(v), C.err)
        dirty_hdr = true
    end
end

local function tcp_accept_pending()
    if not srv_fd then return end
    -- net.accept з timeout=0 — неблокуючий (якщо підтримується)
    -- Якщо ні — пробуємо timeout=1ms
    local ok, cl = pcall(net.accept, srv_fd, 1)
    if ok and cl then
        table.insert(clients, cl)
        tcp_st = "conn(" .. #clients .. ")"
        con_push("[TCP] client connected", C.ok)
        dirty_hdr = true
    end
end

local function tcp_read_all()
    if #clients == 0 then return end
    local dead = {}
    for i, cl in ipairs(clients) do
        local ok, data = pcall(net.receive, cl, 256, 1)
        if ok and data and data ~= "" then
            -- прибрати \r\n
            data = data:gsub("[\r\n]+$", "")
            if data ~= "" then
                con_push("[TCP] " .. data, C.tcp_rx)
                -- дублювати в UART
                uart_send(data)
                -- можна одразу ж "виконати" як команду:
                -- send_command(data)
                -- (не робимо авто-execute, лише показуємо — користувач натискає START)
                input_text = data
                hist_idx   = 0
                dirty_ftr  = true
            end
        elseif not ok then
            table.insert(dead, i)
        end
    end
    -- видалити мертві клієнти (зворотній порядок)
    for i = #dead, 1, -1 do
        pcall(net.close, clients[dead[i]])
        table.remove(clients, dead[i])
    end
    if #dead > 0 then
        tcp_st = #clients > 0 and "conn(" .. #clients .. ")" or "listen"
        con_push("[TCP] " .. #dead .. " client(s) disconnected", C.txt_dim)
        dirty_hdr = true
    end
end

local function tcp_broadcast(msg)
    local dead = {}
    for i, cl in ipairs(clients) do
        local ok = pcall(net.send, cl, msg .. "\r\n")
        if not ok then table.insert(dead, i) end
    end
    for i = #dead, 1, -1 do
        pcall(net.close, clients[dead[i]])
        table.remove(clients, dead[i])
    end
    if #dead > 0 then
        tcp_st = #clients > 0 and "conn(" .. #clients .. ")" or "listen"
        dirty_hdr = true
    end
end

-- ── Надсилання команди ────────────────────────────────────────────────────

local function send_command(cmd)
    if cmd == "" then return end
    hist_push(cmd)
    hist_idx   = 0
    con_push("> " .. cmd, C.sent)
    uart_send(cmd)
    tcp_broadcast("> " .. cmd)
    input_text = ""
    dirty_ftr  = true
end

-- ── Автодоповнення / history навігація ───────────────────────────────────

-- PRESET-команди (розширюй за потреби)
local PRESETS = {
    "help", "status", "reset", "info",
    "gpio read", "gpio write", "adc read",
    "wifi scan", "wifi status",
    "ls", "cat ", "echo ",
}

local function autocomplete(partial)
    if partial == "" then return nil end
    local p = partial:lower()
    for _, cmd in ipairs(PRESETS) do
        if cmd:lower():sub(1, #p) == p then
            return cmd
        end
    end
    -- пошук по history
    for i = #history, 1, -1 do
        if history[i]:lower():sub(1, #p) == p then
            return history[i]
        end
    end
    return nil
end

-- ── Рендеринг ─────────────────────────────────────────────────────────────

local function draw_header()
    display.fill_rect(0, 0, W, HDR_H, C.hdr_bg)
    display.set_text_size(1)

    -- "UART TERM"
    display.set_cursor(4, 7)
    display.set_text_color(C.txt_dim)
    display.print("UART TERM")

    -- WiFi-статус
    local wc = (wifi_st == "ok") and C.ok or
               (wifi_st == "wait") and C.warn or C.err
    display.set_cursor(72, 7)
    display.set_text_color(wc)
    if local_ip ~= "" then
        display.print(local_ip)
    else
        display.print("WiFi:" .. wifi_st)
    end

    -- TCP-статус
    display.set_cursor(172, 7)
    local tc = (tcp_st == "listen" or tcp_st:sub(1,4) == "conn") and C.ok or C.err
    display.set_text_color(tc)
    display.print("T:" .. tcp_st:sub(1,7))

    -- BLE n/a
    display.set_cursor(220, 7)
    display.set_text_color(C.ble_na)
    display.print("B-")

    dirty_hdr = false
end

local function draw_console()
    display.fill_rect(0, CON_Y, W, CON_H, C.bg)
    display.set_text_size(1)

    -- скільки рядків показуємо
    local total  = #console
    -- нижній рядок: total - con_scroll
    local bottom = total - con_scroll
    if bottom < 1 then bottom = 1 end
    local top = bottom - MAX_LINES + 1
    if top < 1 then top = 1 end

    local row = 0
    for i = top, bottom do
        local entry = console[i]
        if entry then
            display.set_cursor(2, CON_Y + row * LINE_H + 1)
            display.set_text_color(entry.color)
            -- обрізати до ~39 символів щоб не вийти за межі
            local line = entry.text
            if #line > 39 then line = line:sub(1, 39) end
            display.print(line)
        end
        row = row + 1
    end

    -- індикатор прокрутки (якщо не внизу)
    if con_scroll > 0 then
        display.set_cursor(W - 20, CON_Y + 2)
        display.set_text_color(C.warn)
        display.print("^" .. con_scroll)
    end

    dirty_con = false
end

local function draw_footer()
    display.fill_rect(0, FTR_Y, W, FTR_H, C.ftr_bg)
    display.draw_rect(0, FTR_Y, W, 1, C.border)
    display.set_text_size(1)

    -- рядок 1: поле вводу
    display.set_cursor(2, FTR_Y + 3)
    display.set_text_color(C.prompt)
    display.print(">")

    local show = input_text
    if #show > 33 then show = show:sub(#show - 32) end
    display.set_cursor(10, FTR_Y + 3)
    display.set_text_color(C.input_txt)
    display.print(show)

    -- курсор-миготіння (простий статичний)
    local cx = 10 + #show * 6
    if cx < W - 2 then
        display.fill_rect(cx, FTR_Y + 3, 2, 8, C.cursor)
    end

    -- рядок 2: autocomplete hint
    local hint = autocomplete(input_text)
    if hint and hint ~= input_text then
        display.set_cursor(10, FTR_Y + 15)
        display.set_text_color(C.txt_dim)
        local ac = hint
        if #ac > 33 then ac = ac:sub(1, 33) end
        display.print(ac)
    end

    -- рядок 3: хінт кнопок
    display.set_cursor(2, FTR_Y + 27)
    display.set_text_color(C.txt_dim)
    display.print("A=kbd B=del UP/DN=hist STA=send")

    dirty_ftr = false
end

-- ── On-screen keyboard (оверлей) ──────────────────────────────────────────

local function spec_x(idx)
    local x = 0
    for i = 1, idx - 1 do x = x + SPEC[i].span * KW end
    return x
end

local function draw_keyboard()
    -- напівпрозорий фон зверху
    display.fill_rect(0, KBD_Y_OFF, W, H - KBD_Y_OFF, display.color565(10, 12, 20))
    display.set_text_size(1)

    -- поле вводу
    display.fill_rect(0, KBD_Y_OFF, W, LINE_H + 4, display.color565(18, 20, 34))
    display.set_cursor(2, KBD_Y_OFF + 2)
    display.set_text_color(C.prompt)
    display.print(">")
    local show = input_text
    if #show > 33 then show = show:sub(#show - 32) end
    display.set_cursor(10, KBD_Y_OFF + 2)
    display.set_text_color(C.input_txt)
    display.print(show)

    local ky_start = KBD_Y_OFF + LINE_H + 6

    -- рядки 0–3: символьні
    for r = 0, 3 do
        for c = 0, 9 do
            local sel = (r == kbd_cr and c == kbd_cc)
            local bg  = sel and C_SEL or C_KEY
            local fg  = sel and C_STX or C_KTX
            local x   = c * KW
            local y   = ky_start + r * KH
            display.fill_rect(x + 1, y + 1, KW - 2, KH - 2, bg)
            display.set_cursor(x + (KW - 6) // 2, y + (KH - 8) // 2)
            display.set_text_color(fg)
            display.print(KEYS[r + 1][c + 1])
        end
    end

    -- рядок 4: спецклавіші
    local y = ky_start + 4 * KH
    for i, s in ipairs(SPEC) do
        local sel = (kbd_cr == 4 and SPEC_MAP[kbd_cc] == i)
        local bg  = sel and C_SP_SEL or C_SP_BG
        local fg  = sel and C_STX or C_KTX
        local x   = spec_x(i)
        local sw  = s.span * KW
        display.fill_rect(x + 1, y + 1, sw - 2, KH - 2, bg)
        display.set_cursor(x + (sw - #s.label * 6) // 2, y + (KH - 8) // 2)
        display.set_text_color(fg)
        display.print(s.label)
    end
end

local function kbd_do_key()
    if kbd_cr < 4 then
        if #input_text < MAX_INPUT then
            input_text = input_text .. KEYS[kbd_cr + 1][kbd_cc + 1]
        end
    else
        local act = SPEC[SPEC_MAP[kbd_cc]].action
        if act == "sp"   then if #input_text < MAX_INPUT then input_text = input_text .. " " end
        elseif act == "del"  then if #input_text > 0 then input_text = input_text:sub(1, #input_text - 1) end
        elseif act == "dash" then if #input_text < MAX_INPUT then input_text = input_text .. "-" end
        elseif act == "us"   then if #input_text < MAX_INPUT then input_text = input_text .. "_" end
        elseif act == "ok"   then kbd_active = false; dirty_con = true; dirty_ftr = true
        elseif act == "esc"  then kbd_active = false; dirty_con = true; dirty_ftr = true
        end
    end
end

-- ── KeiraOS callbacks ─────────────────────────────────────────────────────

function lilka.init()
    display.set_text_size(1)
    con_push("=== UART Terminal v1.0 ===", C.ok)
    con_push("BLE n/a (no Lua BLE API)", C.ble_na)
    con_push("WiFi TCP mode: :" .. TCP_PORT, C.txt)

    uart_init()
    wifi_init()
end

function lilka.update(delta)
    t_total     = t_total + delta
    t_reconnect = t_reconnect + delta

    local s = controller.get_state()

    -- ── Keyboard overlay ────────────────────────────────────────────────
    if kbd_active then
        if s.up.justPressed    then kbd_cr = (kbd_cr - 1 + KBD_ROWS) % KBD_ROWS end
        if s.down.justPressed  then kbd_cr = (kbd_cr + 1) % KBD_ROWS end
        if s.left.justPressed  then kbd_cc = (kbd_cc - 1 + 10) % 10 end
        if s.right.justPressed then kbd_cc = (kbd_cc + 1) % 10 end
        if s.a.justPressed     then kbd_do_key() end
        if s.b.justPressed then
            if #input_text > 0 then input_text = input_text:sub(1, #input_text - 1) end
        end
        if s.start.justPressed  then kbd_active = false; dirty_con = true; dirty_ftr = true end
        if s.select.justPressed then kbd_active = false; dirty_con = true; dirty_ftr = true end
        return
    end

    -- ── Основні кнопки (коли клавіатура не активна) ──────────────────
    if s.a.justPressed then
        -- відкрити on-screen keyboard
        kbd_active = true
        hist_idx   = 0
        dirty_con  = true
        dirty_ftr  = true
        return
    end

    if s.b.justPressed then
        -- backspace у полі вводу
        if #input_text > 0 then
            input_text = input_text:sub(1, #input_text - 1)
            dirty_ftr  = true
        end
    end

    if s.up.justPressed then
        -- скрол консолі вгору АБО навігація history
        if #history > 0 then
            hist_idx = hist_idx + 1
            if hist_idx > #history then hist_idx = #history end
            input_text = history[#history - hist_idx + 1]
            dirty_ftr  = true
        else
            con_scroll = con_scroll + 1
            local max_scroll = #console - MAX_LINES
            if max_scroll < 0 then max_scroll = 0 end
            if con_scroll > max_scroll then con_scroll = max_scroll end
            dirty_con = true
        end
    end

    if s.down.justPressed then
        if hist_idx > 0 then
            hist_idx = hist_idx - 1
            if hist_idx == 0 then
                input_text = ""
            else
                input_text = history[#history - hist_idx + 1]
            end
            dirty_ftr = true
        else
            if con_scroll > 0 then
                con_scroll = con_scroll - 1
                dirty_con  = true
            end
        end
    end

    if s.c.justPressed then
        -- автодоповнення
        local hint = autocomplete(input_text)
        if hint then
            input_text = hint
            hist_idx   = 0
            dirty_ftr  = true
        end
    end

    if s.start.justPressed then
        send_command(input_text)
    end

    if s.select.justPressed then
        for _, cl in ipairs(clients) do pcall(net.close, cl) end
        if srv_fd then pcall(net.close, srv_fd) end
        pcall(wifi.disconnect)
        util.exit()
    end

    -- ── Фонові задачі ────────────────────────────────────────────────────

    -- Перевірка WiFi і старт TCP-сервера
    if wifi_st == "wait" or wifi_st == "off" then
        if t_reconnect >= 2.0 then
            t_reconnect = 0.0
            local ok2, ip = pcall(wifi.get_local_ip)
            if ok2 and ip and ip ~= "0.0.0.0" and ip ~= "" then
                local_ip = ip
                wifi_st  = "ok"
                dirty_hdr = true
                con_push("[WiFi] " .. ip, C.ok)
                tcp_start()
            end
        end
    end

    -- Reconnect якщо WiFi упав
    if wifi_st == "ok" and t_reconnect >= RECONNECT_INTERVAL then
        t_reconnect = 0.0
        local ok2, ip = pcall(wifi.get_local_ip)
        if not ok2 or not ip or ip == "0.0.0.0" or ip == "" then
            wifi_st   = "off"
            tcp_st    = "off"
            srv_fd    = nil
            clients   = {}
            local_ip  = ""
            dirty_hdr = true
            con_push("[WiFi] lost, reconnect...", C.warn)
            wifi_init()
        end
    end

    -- Прийняти нових TCP-клієнтів
    if srv_fd then
        tcp_accept_pending()
    end

    -- Читати дані від TCP-клієнтів
    if #clients > 0 then
        tcp_read_all()
    end

    -- Читати UART
    uart_read_pending()
end

function lilka.draw()
    if first_draw then
        display.fill_screen(C.bg)
        first_draw = false
        dirty_hdr  = true
        dirty_con  = true
        dirty_ftr  = true
    end

    if kbd_active then
        -- перемалювати всю область клавіатури + поле вводу
        draw_keyboard()
        dirty_ftr = true  -- після закриття клавіатури — оновити footer
        display.queue_draw()
        return
    end

    if dirty_hdr then draw_header() end
    if dirty_con then draw_console() end
    if dirty_ftr then draw_footer() end

    display.queue_draw()
end
