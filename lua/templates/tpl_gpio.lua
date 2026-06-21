-- tpl_gpio.lua
-- Шаблон: GPIO розширювача.
-- Читає P6/P7/P8 як ADC, пише P4 як цифровий вихід (LED/реле).
-- P3=48, P4=47(OUT), P5=21, P6=14(ADC), P7=13(ADC), P8=12(ADC)

local OUT_PIN  = 47          -- P4: цифровий вихід
local ADC_PINS = {14, 13, 12} -- P6, P7, P8
local ADC_NAMES = {"P6", "P7", "P8"}
local adc_idx  = 1
local out_on   = false

local W = display.width
local H = display.height

function lilka.init()
    gpio.set_mode(OUT_PIN, gpio.OUTPUT)
    gpio.write(OUT_PIN, gpio.LOW)
    for _, p in ipairs(ADC_PINS) do
        gpio.set_mode(p, gpio.INPUT)
    end
    display.set_text_size(1)
end

function lilka.update(delta)
    local s = controller.get_state()

    if s.a.justPressed then
        adc_idx = (adc_idx % #ADC_PINS) + 1
    end

    if s.b.justPressed then
        out_on = not out_on
        gpio.write(OUT_PIN, out_on and gpio.HIGH or gpio.LOW)
    end

    if s.up.justPressed then
        gpio.write(OUT_PIN, gpio.LOW)
        util.exit()
    end
end

function lilka.draw()
    display.fill_screen(display.colors.black)

    -- ADC значення
    local raw = gpio.analog_read(ADC_PINS[adc_idx])
    local volts = raw * 3.3 / 4095

    display.set_text_size(1)
    display.set_cursor(4, 10)
    display.set_text_color(display.color565(100, 180, 255))
    display.print("ADC  " .. ADC_NAMES[adc_idx])

    display.set_text_size(3)
    display.set_cursor(10, 40)
    display.set_text_color(display.color565(255, 255, 255))
    display.print(raw)

    display.set_text_size(2)
    display.set_cursor(10, 100)
    display.set_text_color(display.color565(0, 220, 80))
    display.print(string.format("%.3f V", volts))

    -- Бар ADC
    local bar_w = math.floor(raw / 4095 * (W - 20))
    display.fill_rect(10, 140, W - 20, 16, display.color565(20, 20, 20))
    display.fill_rect(10, 140, bar_w, 16, display.color565(0, 180, 80))

    -- Стан виходу P4
    display.set_text_size(1)
    display.set_cursor(4, 170)
    display.set_text_color(out_on and display.color565(255, 200, 0) or display.color565(60, 60, 60))
    display.print("P4 OUT: " .. (out_on and "HIGH (LED on)" or "LOW  (LED off)"))

    display.set_cursor(4, H - 12)
    display.set_text_color(display.color565(50, 50, 50))
    display.print("[A] pin  [B] toggle OUT  [UP] exit")

    display.queue_draw()
end
