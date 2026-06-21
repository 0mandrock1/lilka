-- adc_scope.lua — ADC осцилоскоп: P6/P7/P8 + buzzer + freeze
-- A:пін  B:бузер  C:freeze  SELECT:скид  START:вихід

local W = display.width    -- 240
local H = display.height   -- 280

-- Layout: HDR(20) | WAVE(178) | INFO(54) | HINT(28) = 280
local WAVE_Y = 20
local WAVE_H = 178
local INFO_Y = WAVE_Y + WAVE_H       -- 198
local INFO_H = 54
local HINT_Y = INFO_Y + INFO_H       -- 252
local HINT_H = H - HINT_Y            -- 28

local PINS      = {14, 13, 12}
local PIN_NAMES = {"P6", "P7", "P8"}
local pin_idx   = 1

local buf  = {}
local head = 1
for i = 1, W do buf[i] = 2048 end

local buz_on = false
local frozen = false

local COL_BG   = display.color565(0, 0, 0)
local COL_WAVE = display.color565(0, 255, 120)
local COL_FRZ  = display.color565(200, 80, 255)
local COL_BUZ  = display.color565(255, 215, 0)
local COL_PIN  = display.color565(100, 180, 255)
local COL_DIM  = display.color565(55, 55, 55)
local COL_HDR  = display.color565(160, 160, 160)

-- Ротуючі хінти
local HINTS = {
    "A:pin  B:buz  C:frz  SEL:rst",
    "ADC 0~3.3V  12-bit (0..4095)",
    "P6=GPIO14  P7=GPIO13  P8=GPIO12",
    "START = exit",
}
local hint_idx   = 1
local hint_timer = 0.0
local HINT_INT   = 5.0

-- Dirty tracking
local prev_hint  = nil
local header_ok  = false

function lilka.init()
    for _, p in ipairs(PINS) do gpio.set_mode(p, gpio.INPUT) end
    display.set_text_size(1)
    header_ok = false
    prev_hint = nil
end

function lilka.update(delta)
    hint_timer = hint_timer + delta
    if hint_timer >= HINT_INT then
        hint_timer = hint_timer - HINT_INT
        hint_idx   = (hint_idx % #HINTS) + 1
    end

    local s = controller.get_state()
    if s.a.justPressed      then pin_idx = (pin_idx % #PINS) + 1 end
    if s.b.justPressed      then
        buz_on = not buz_on
        if not buz_on then pcall(buzzer.stop) end
    end
    if s.c.justPressed      then frozen = not frozen end
    if s.select.justPressed then
        for i = 1, W do buf[i] = 2048 end; head = 1
    end
    if s.start.justPressed  then util.exit() end

    if not frozen then
        local ok, val = pcall(gpio.analog_read, PINS[pin_idx])
        if ok then
            buf[head] = val
            head = (head % W) + 1
            if buz_on then
                pcall(buzzer.play, 200 + math.floor(val / 4095 * 1200))
            end
        end
    end
end

function lilka.draw()
    local cur_col = frozen and COL_FRZ or COL_WAVE

    -- Заголовок (один раз — він не змінюється)
    if not header_ok then
        display.fill_rect(0, 0, W, WAVE_Y, COL_BG)
        display.set_text_size(1)
        display.set_cursor(84, 6)
        display.set_text_color(COL_HDR)
        display.print("ADC SCOPE")
        header_ok = true
    end

    -- Хвиля (завжди, це суть осцилоскопу)
    display.fill_rect(0, WAVE_Y, W, WAVE_H, COL_BG)
    for i = 0, W - 1, 3 do
        local idx = (head + i - 1) % W + 1
        local v   = buf[idx]
        local y   = WAVE_Y + math.floor((1 - v / 4095) * (WAVE_H - 2))
        if y < WAVE_Y             then y = WAVE_Y end
        if y > WAVE_Y + WAVE_H - 2 then y = WAVE_Y + WAVE_H - 2 end
        display.fill_rect(i, y, 3, 2, cur_col)
    end

    -- Інфо-зона (значення змінюються — перемальовуємо завжди)
    display.fill_rect(0, INFO_Y, W, INFO_H, COL_BG)

    local last_idx = (head - 2 + W) % W + 1
    local cur_val  = buf[last_idx]
    local voltage  = cur_val * 3.3 / 4095

    -- Значення (велике)
    display.set_text_size(2)
    display.set_cursor(4, INFO_Y + 4)
    display.set_text_color(cur_col)
    display.print(string.format("%4d", cur_val))

    -- Вольтаж
    display.set_text_size(1)
    display.set_cursor(4, INFO_Y + 24)
    display.set_text_color(display.color565(200, 200, 200))
    display.print(string.format("%.3fV", voltage))

    -- Назва піна (праворуч)
    display.set_cursor(150, INFO_Y + 4)
    display.set_text_color(COL_PIN)
    display.print(PIN_NAMES[pin_idx])

    -- Режим (праворуч, нижче)
    display.set_cursor(150, INFO_Y + 18)
    if frozen then
        display.set_text_color(COL_FRZ)
        display.print("FREEZE")
    elseif buz_on then
        display.set_text_color(COL_BUZ)
        display.print("BUZ ON")
    else
        display.set_text_color(COL_DIM)
        display.print("live")
    end

    -- Прогрес-бар напруги
    local bar_w = math.floor(cur_val / 4095 * (W - 8))
    if bar_w < 0 then bar_w = 0 end
    if bar_w > W - 8 then bar_w = W - 8 end
    display.fill_rect(4, INFO_Y + 38, W - 8, 8, display.color565(20, 20, 20))
    if bar_w > 0 then
        display.fill_rect(4, INFO_Y + 38, bar_w, 8, cur_col)
    end

    -- Хінт (тільки при зміні — раз на 5 секунд)
    local cur_hint = HINTS[hint_idx]
    if cur_hint ~= prev_hint then
        display.fill_rect(0, HINT_Y, W, HINT_H, COL_BG)
        display.set_text_size(1)
        display.set_cursor(4, HINT_Y + 10)
        display.set_text_color(display.color565(50, 50, 70))
        display.print(cur_hint)
        prev_hint = cur_hint
    end

    display.queue_draw()
end
