-- keyboard.lua  ·  екранна клавіатура (Lilka / KeiraOS)
-- d-pad: навігація  A: вибрати/ввести  B: backspace
-- START: підтвердити та вийти  SELECT: скасувати

local W, H = display.width, display.height   -- 240, 280

local C = {
    bg      = display.color565(10, 10, 15),
    field   = display.color565(18, 18, 28),
    border  = display.color565(50, 50, 70),
    key     = display.color565(38, 40, 58),
    sel     = display.color565(70, 110, 220),
    txt     = display.color565(180, 185, 210),
    sel_txt = display.color565(255, 255, 255),
    input   = display.color565(220, 230, 255),
    cursor  = display.color565(255, 200, 0),
    hint    = display.color565(55, 55, 75),
    sp_bg   = display.color565(30, 55, 95),
    sp_sel  = display.color565(80, 150, 255),
}

local KEYS = {
    {"1","2","3","4","5","6","7","8","9","0"},
    {"Q","W","E","R","T","Y","U","I","O","P"},
    {"A","S","D","F","G","H","J","K","L",";"},
    {"Z","X","C","V","B","N","M",",",".","/"},
}

-- рядок 4: {label, span (в колонках по 24px), action}
local SPEC = {
    {label="SPACE", span=4, action="sp"},
    {label="DEL",   span=2, action="del"},
    {label="ENTER", span=3, action="ok"},
    {label="ESC",   span=1, action="esc"},
}

-- карта col → індекс SPEC (заповнюється при завантаженні)
local SPEC_MAP = {}
do
    local col = 0
    for i, s in ipairs(SPEC) do
        for _ = 1, s.span do
            SPEC_MAP[col] = i
            col = col + 1
        end
    end
end

local FIELD_H = 50
local KBD_Y   = FIELD_H
local NROWS   = 5
local KW      = W // 10               -- 24 px
local KH      = (H - KBD_Y) // NROWS  -- 46 px

local text    = ""
local MAX_LEN = 40
local cr, cc  = 0, 0   -- cursor row, col (0-indexed)

local dirty_txt = true
local dirty_kbd = true

-- ── малювання ────────────────────────────────────────────────────────────

local function draw_field()
    display.set_text_size(1)
    display.fill_rect(0, 0, W, FIELD_H, C.field)
    display.draw_rect(0, 0, W, FIELD_H, C.border)

    display.set_cursor(4, 4)
    display.set_text_color(C.hint)
    display.print("INPUT:")

    -- показуємо останні ~33 символи
    local show = text
    if #show > 33 then show = show:sub(#show - 32) end

    display.fill_rect(4, 16, W - 8, 10, C.field)
    display.set_cursor(4, 16)
    display.set_text_color(C.input)
    display.print(show)

    -- курсор-риска
    local cx = 4 + #show * 6
    if cx < W - 4 then
        display.fill_rect(cx, 16, 2, 9, C.cursor)
    end

    display.set_cursor(4, 32)
    display.set_text_color(C.hint)
    display.print("A=type  B=del  START=ok  SEL=cancel")

    dirty_txt = false
end

local function spec_x(idx)
    local x = 0
    for i = 1, idx - 1 do x = x + SPEC[i].span * KW end
    return x
end

local function draw_kbd()
    display.set_text_size(1)
    display.fill_rect(0, KBD_Y, W, H - KBD_Y, C.bg)

    -- рядки 0–3
    for r = 0, 3 do
        for c = 0, 9 do
            local sel = (r == cr and c == cc)
            local bg  = sel and C.sel or C.key
            local fg  = sel and C.sel_txt or C.txt
            local x   = c * KW
            local y   = KBD_Y + r * KH
            display.fill_rect(x + 1, y + 1, KW - 2, KH - 2, bg)
            display.set_cursor(x + (KW - 6) // 2, y + (KH - 8) // 2)
            display.set_text_color(fg)
            display.print(KEYS[r + 1][c + 1])
        end
    end

    -- рядок 4: спецклавіші
    local y = KBD_Y + 4 * KH
    for i, s in ipairs(SPEC) do
        local sel  = (cr == 4 and SPEC_MAP[cc] == i)
        local bg   = sel and C.sp_sel or C.sp_bg
        local fg   = sel and C.sel_txt or C.txt
        local x    = spec_x(i)
        local sw   = s.span * KW
        display.fill_rect(x + 1, y + 1, sw - 2, KH - 2, bg)
        display.set_cursor(x + (sw - #s.label * 6) // 2, y + (KH - 8) // 2)
        display.set_text_color(fg)
        display.print(s.label)
    end

    dirty_kbd = false
end

-- ── вибір клавіші ─────────────────────────────────────────────────────────

local function do_key()
    if cr < 4 then
        if #text < MAX_LEN then
            text = text .. KEYS[cr + 1][cc + 1]
            dirty_txt = true
        end
    else
        local act = SPEC[SPEC_MAP[cc]].action
        if act == "sp" then
            if #text < MAX_LEN then text = text .. " "; dirty_txt = true end
        elseif act == "del" then
            if #text > 0 then text = text:sub(1, #text - 1); dirty_txt = true end
        elseif act == "ok" then
            util.exit()
        elseif act == "esc" then
            text = ""; util.exit()
        end
    end
end

-- ── KeiraOS callbacks ─────────────────────────────────────────────────────

function lilka.init()
    display.set_text_size(1)
end

function lilka.update(delta)
    local s = controller.get_state()

    if s.up.justPressed    then cr = (cr - 1 + NROWS) % NROWS; dirty_kbd = true end
    if s.down.justPressed  then cr = (cr + 1) % NROWS;         dirty_kbd = true end
    if s.left.justPressed  then cc = (cc - 1 + 10) % 10;       dirty_kbd = true end
    if s.right.justPressed then cc = (cc + 1) % 10;            dirty_kbd = true end

    if s.a.justPressed then
        do_key()
        dirty_kbd = true
    end

    if s.b.justPressed then
        if #text > 0 then text = text:sub(1, #text - 1); dirty_txt = true end
    end

    if s.start.justPressed  then util.exit() end
    if s.select.justPressed then text = ""; util.exit() end
end

function lilka.draw()
    if dirty_txt then draw_field() end
    if dirty_kbd then draw_kbd() end
    display.queue_draw()
end
