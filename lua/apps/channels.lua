-- channels.lua — 4-канальний пульт: GPIO HIGH/LOW + TCP tally

local HOST = "192.168.1.100"
local PORT = 9577
local W    = display.width   -- 240
local H    = display.height  -- 280

local PINS   = {48, 47, 21, 14}
local LABELS = {"A", "B", "C", "D"}
local PNAMES = {"P3", "P4", "P5", "P6"}
local RGB    = {
    {255, 60,  60},
    { 60, 215, 60},
    { 60, 140, 255},
    {255, 210,  0},
}

local BG = display.color565(8, 8, 12)
local COLORS     = {}
local COLORS_DIM = {}
for i, c in ipairs(RGB) do
    COLORS[i]     = display.color565(c[1], c[2], c[3])
    COLORS_DIM[i] = display.color565(c[1]//6, c[2]//6, c[3]//6)
end

-- Layout: HDR(24) | ROW1(112) | GAP(4) | ROW2(112) | FTR(28) = 280
local HDR_H = 24
local FTR_H = 28
local GAP   = 4
local BTN_W = 118                                  -- (240-4)//2
local BTN_H = (H - HDR_H - FTR_H - GAP) // 2     -- 112
local FTR_Y = H - FTR_H                           -- 252

local POS = {
    {0,         HDR_H},
    {BTN_W+GAP, HDR_H},
    {0,         HDR_H + BTN_H + GAP},
    {BTN_W+GAP, HDR_H + BTN_H + GAP},
}

-- Стан
local fd         = nil
local net_st     = "---"
local last_ch    = 0
local ch_on      = {false, false, false, false}
local t_total    = 0
local t_last_try = 0

-- Dirty tracking (nil = ще не намальовано)
local prev_ch_on  = {nil, nil, nil, nil}
local prev_net_st = nil
local prev_lch    = nil
local prev_hint   = nil
local first_draw  = true

-- Ротуючі хінти
local HINTS = {
    "A / B / C / D   •   START = exit",
    "GPIO: P3=48  P4=47  P5=21  P6=14",
    "Hold = HIGH   Release = LOW",
    "TCP " .. HOST .. ":" .. PORT,
}
local hint_idx   = 1
local hint_timer = 0.0
local HINT_INT   = 4.0

local function connect()
    if fd then pcall(net.close, fd) end
    local r = net.connect(HOST, PORT, 400)
    if r then fd = r; net_st = "NET"
    else      fd = nil; net_st = "off" end
end

local function send_ch(i)
    if not fd then return end
    local ok = pcall(net.send, fd, LABELS[i] .. "\n")
    if not ok then pcall(net.close, fd); fd = nil; net_st = "off" end
end

function lilka.init()
    for _, p in ipairs(PINS) do
        gpio.set_mode(p, gpio.OUTPUT)
        gpio.write(p, gpio.LOW)
    end
    display.set_text_size(1)
    connect()
end

function lilka.update(delta)
    t_total    = t_total + delta
    hint_timer = hint_timer + delta

    if hint_timer >= HINT_INT then
        hint_timer = hint_timer - HINT_INT
        hint_idx   = (hint_idx % #HINTS) + 1
    end

    local s = controller.get_state()

    if s.a.justPressed  then gpio.write(PINS[1], gpio.HIGH); ch_on[1]=true;  last_ch=1; send_ch(1) end
    if s.a.justReleased then gpio.write(PINS[1], gpio.LOW);  ch_on[1]=false end
    if s.b.justPressed  then gpio.write(PINS[2], gpio.HIGH); ch_on[2]=true;  last_ch=2; send_ch(2) end
    if s.b.justReleased then gpio.write(PINS[2], gpio.LOW);  ch_on[2]=false end
    if s.c.justPressed  then gpio.write(PINS[3], gpio.HIGH); ch_on[3]=true;  last_ch=3; send_ch(3) end
    if s.c.justReleased then gpio.write(PINS[3], gpio.LOW);  ch_on[3]=false end
    if s.d.justPressed  then gpio.write(PINS[4], gpio.HIGH); ch_on[4]=true;  last_ch=4; send_ch(4) end
    if s.d.justReleased then gpio.write(PINS[4], gpio.LOW);  ch_on[4]=false end

    if not fd and t_total - t_last_try >= 10 then
        t_last_try = t_total
        connect()
    end

    if s.start.justPressed then
        for _, p in ipairs(PINS) do gpio.write(p, gpio.LOW) end
        if fd then pcall(net.close, fd) end
        util.exit()
    end
end

local function draw_button(i)
    local x   = POS[i][1]
    local y   = POS[i][2]
    local on  = ch_on[i]
    local col = on and COLORS[i] or COLORS_DIM[i]
    local tc  = on and display.color565(0,0,0) or COLORS[i]

    display.fill_rect(x, y, BTN_W, BTN_H, col)

    -- Велика літера (по центру кнопки, розмір 3 = 18×24px)
    display.set_text_size(3)
    display.set_cursor(x + 50, y + 44)
    display.set_text_color(tc)
    display.print(LABELS[i])

    -- Назва піна (знизу)
    display.set_text_size(1)
    display.set_cursor(x + 4, y + BTN_H - 12)
    display.set_text_color(tc)
    display.print(PNAMES[i] .. " G" .. PINS[i])

    prev_ch_on[i] = on
end

local function draw_header()
    display.fill_rect(0, 0, W, HDR_H, BG)
    display.set_text_size(1)
    display.set_cursor(6, 8)
    display.set_text_color(display.color565(120, 120, 120))
    display.print("CHANNELS")

    local stc = (net_st == "NET")
        and display.color565(0, 200, 100)
         or display.color565(160, 60, 60)
    display.set_cursor(W - 24, 8)
    display.set_text_color(stc)
    display.print(net_st)

    prev_net_st = net_st
end

local function draw_footer()
    display.fill_rect(0, FTR_Y, W, FTR_H, BG)
    display.set_text_size(1)

    -- Рядок 1: останній канал (якщо є)
    if last_ch > 0 then
        display.set_cursor(6, FTR_Y + 4)
        display.set_text_color(COLORS[last_ch])
        display.print("LAST: " .. LABELS[last_ch])
    end

    -- Рядок 2: поточний хінт
    display.set_cursor(6, FTR_Y + 16)
    display.set_text_color(display.color565(55, 55, 75))
    display.print(HINTS[hint_idx])

    prev_lch  = last_ch
    prev_hint = HINTS[hint_idx]
end

function lilka.draw()
    -- Перший кадр: намалювати зазор між рядами кнопок
    if first_draw then
        display.fill_rect(0, HDR_H + BTN_H, W, GAP, BG)
        first_draw = false
    end

    -- Кнопки — тільки змінені
    for i = 1, 4 do
        if ch_on[i] ~= prev_ch_on[i] then
            draw_button(i)
        end
    end

    -- Заголовок — тільки при зміні net_st
    if net_st ~= prev_net_st then
        draw_header()
    end

    -- Підвал — при зміні хінту або last_ch
    if HINTS[hint_idx] ~= prev_hint or last_ch ~= prev_lch then
        draw_footer()
    end

    display.queue_draw()
end
