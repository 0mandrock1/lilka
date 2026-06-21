-- tpl_graphics.lua
-- Шаблон: графіка — скролінгова стрічка, анімація, палітра кольорів.
-- Демонструє: fill_rect, draw_pixel, color565, set_text_size, анімація через delta.

local W = display.width
local H = display.height

-- Анімаційний стан
local t      = 0.0      -- час (сек)
local scroll = 0        -- горизонтальний скрол тексту
local TICKER = "LILKA ESP32-S3 · KeiraOS · Lua · "

-- Кольорова палітра (7 смуг)
local PALETTE = {
    {255,  60,  60},
    {255, 160,   0},
    {255, 230,   0},
    { 60, 200,  60},
    {  0, 160, 255},
    {100,  60, 255},
    {220,  60, 255},
}

local function hue_stripe(y, total_h)
    local idx = math.floor(y / total_h * #PALETTE) + 1
    if idx < 1 then idx = 1 end
    if idx > #PALETTE then idx = #PALETTE end
    local c = PALETTE[idx]
    return display.color565(c[1], c[2], c[3])
end

function lilka.init()
    display.set_text_size(1)
end

function lilka.update(delta)
    t      = t + delta
    scroll = (scroll + 2) % (W + #TICKER * 6)

    local s = controller.get_state()
    if s.up.justPressed then util.exit() end
end

function lilka.draw()
    display.fill_screen(display.colors.black)

    -- Кольорові смуги фону
    local stripe_h = 4
    for y = 0, H - 1, stripe_h do
        display.fill_rect(0, y, W, stripe_h, hue_stripe(y, H))
    end

    -- Темний оверлей + тонкі палітрові лінії
    display.fill_rect(0, 0, W, H, display.color565(0, 0, 0))
    for i, c in ipairs(PALETTE) do
        local ly = math.floor((i - 1) / #PALETTE * H)
        display.fill_rect(0, ly, W, 1, display.color565(c[1], c[2], c[3]))
    end

    -- Синусоїдна хвиля (пікселі)
    for x = 0, W - 1 do
        local y = H // 2 + math.floor(math.sin(x * 0.05 + t * 3) * 40)
        display.draw_pixel(x, y, display.color565(0, 255, 160))
    end

    -- Пульсуюче коло
    local r = 20 + math.floor(math.sin(t * 2) * 10)
    display.draw_circle(W // 2, H // 2, r, display.color565(255, 255, 255))

    -- Тікер внизу
    display.set_text_size(1)
    display.set_cursor(W - scroll, H - 14)
    display.set_text_color(display.color565(255, 255, 255))
    display.print(TICKER .. TICKER)

    display.queue_draw()
end
