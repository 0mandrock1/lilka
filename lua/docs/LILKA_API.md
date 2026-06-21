# Lilka API — Шпаргалка

Швідкий довідник Lua функцій для Lilka (KeiraOS).

---

## Основна структура

```lua
function lilka.init() end
function lilka.update(delta) end   -- delta в секундах, ~30 FPS
function lilka.draw() end           -- закінчи display.queue_draw()
```

---

## Кнопки (controller)

```lua
local s = controller.get_state()

-- Властивості кожної кнопки:
-- .pressed / .justPressed / .justReleased

s.a / s.b / s.c / s.d
s.up / s.down / s.left / s.right
s.select / s.start
s.any

-- Приклад
if s.a.justPressed then ... end
if s.start.pressed then ... end
```

---

## Дисплей (display) — 240×280

### Геометрія
```lua
display.width   -- 240
display.height  -- 280

display.fill_screen(color)
display.fill_rect(x, y, w, h, color)
display.draw_rect(x, y, w, h, color)
display.draw_circle(x, y, r, color)
display.fill_circle(x, y, r, color)
display.draw_pixel(x, y, color)
display.draw_line(x1, y1, x2, y2, color)
```

### Текст
```lua
display.set_cursor(x, y)
display.set_text_size(n)           -- 1, 2, 3...
display.set_text_color(color)
display.set_text_bg_color(color)
display.print("text")
display.print(123)
```

### Кольори
```lua
color = display.color565(r, g, b)  -- r,g,b ∈ 0-255

-- Готові
display.colors.black / white / red / green / blue / cyan / magenta / yellow
```

### Обов'язково
```lua
display.queue_draw()  -- В кінці lilka.draw()
```

---

## GPIO

```lua
gpio.set_mode(pin, mode)      -- INPUT / OUTPUT / INPUT_PULLUP / INPUT_PULLDOWN
gpio.write(pin, gpio.HIGH)    -- HIGH / LOW
gpio.read(pin)                -- 0 або 1

gpio.analog_read(pin)         -- 0..4095 (12-bit ADC)
```

**Піни:** P6=14, P7=13, P8=12, P5=21, P4=47, P3=48

---

## Buzzer

```lua
buzzer.play(freq)              -- Hz
buzzer.play(freq, duration_ms)
buzzer.stop()

buzzer.play_melody(tones, tempo)
-- tones = {{notes.C4, 500}, {notes.D4, 500}}
-- notes.C4 / notes.D4 / notes.E4 / ... / notes.REST
```

---

## WiFi

```lua
wifi.connect(ssid, password)
wifi.disconnect()
wifi.get_local_ip()            -- "x.x.x.x"
wifi.get_status()
wifi.get_mac()
wifi.scan()                    -- список SSID
wifi.set_config(ip, gw, subnet, dns1, dns2)
```

---

## TCP (net) — Тільки TCP, без UDP!

```lua
local fd, err = net.connect(host, port, timeout_ms)
net.send(fd, data_string)
local data, err = net.receive(fd, max_bytes, timeout_ms)
net.close(fd)
net.settimeout(fd, timeout_ms)

-- Сервер
local srv = net.listen(port, backlog)
local client = net.accept(srv, timeout_ms)
```

---

## Утиліти (util)

```lua
util.exit()
util.sleep(milliseconds)
```

---

## Інші модулі

audio, http, httpserver, mqtt, i2c, spi, pwm, serial, sdcard, state, crypto, ws2812

---

## Частові помилки

| ❌ Неправильно | ✅ Правильно |
|---|---|
| `display.colors.white` | `display.color565(255, 255, 255)` |
| `s.a == true` | `s.a.justPressed` |
| `math.max(a, b)` | `if a > b then a else b end` |
| забув `queue_draw()` | `display.queue_draw()` в кінці draw() |

---

**Остання оновка:** 2026-06-19
