---
name: lilka-hardware
description: Апаратні характеристики та API Лілки - українська ESP32-S3 DIY консоль
metadata: 
  node_type: memory
  type: reference
  originSessionId: f8a5baee-7acb-4adb-b884-6d78b74e1aa1
---

# Лілка — апаратна частина

**Що це:** Українська open-source DIY портативна консоль/мікроконтролер  
**GitHub:** https://github.com/lilka-dev  
**Документація:** https://docs.lilka.dev  

## Мікроконтролер

- ESP32-S3-WROOM-1-N16R8
- Дисплей: 1.69" IPS 240×280 (ST7789)
- Звук: I2S DAC MAX98357A + buzzer GPIO 11
- SD-карта, WiFi, BLE

## GPIO піни (Лілка v2)

| Кнопка | GPIO |
|--------|------|
| UP     | 38   |
| DOWN   | 41   |
| LEFT   | 39   |
| RIGHT  | 40   |
| SELECT | 0    |
| START  | 4    |
| A      | 5    |
| B      | 6    |
| C      | 10   |
| D      | 9    |

**Інші:**
- Buzzer: GPIO 11
- Battery ADC: GPIO 3
- Sleep: GPIO 46

**Expansion connector (ADC-capable):**
- P3 = GPIO 48
- P4 = GPIO 47
- P5 = GPIO 21
- P6 = GPIO 14 (ADC2 ch3)
- P7 = GPIO 13 (ADC2 ch2)
- P8 = GPIO 12 (ADC2 ch1)

**SPI дисплей:** SCK 18, MOSI 17, MISO 8, DC 15, CS 7  
**I2S audio:** BCLK 42, DOUT 2, LRCK 1

## KeiraOS — Lua API

### Структура програми
```lua
function lilka.init() ... end
function lilka.update(delta) ... end  -- 30fps, delta в секундах
function lilka.draw() ... end
```

### controller
```lua
local s = controller.get_state()
-- s.up / s.down / s.left / s.right / s.a / s.b / s.c / s.d / s.select / s.start / s.any
-- Кожна кнопка: s.a.pressed, s.a.justPressed, s.a.justReleased
```

### display (240×280)
```lua
display.width, display.height
display.fill_screen(color)
display.fill_rect(x, y, w, h, color)
display.draw_rect(x, y, w, h, color)
display.draw_line(x1, y1, x2, y2, color)
display.draw_circle(x, y, r, color)
display.fill_circle(x, y, r, color)
display.set_cursor(x, y)
display.set_text_size(n)
display.set_text_color(color)
display.print(str)
display.color565(r, g, b)
display.colors.black / white / red / green / blue / cyan / magenta / ...
display.queue_draw()   -- обов'язково наприкінці draw()
```

### gpio
```lua
gpio.set_mode(pin, gpio.INPUT)  -- INPUT / OUTPUT / INPUT_PULLUP / INPUT_PULLDOWN
gpio.write(pin, gpio.HIGH)      -- HIGH / LOW
gpio.read(pin)                  -- повертає 0 або 1
gpio.analog_read(pin)           -- 0..4095 (12-bit ADC)
```

### buzzer
```lua
buzzer.play(freq)               -- грає тон (Hz)
buzzer.play(freq, duration_ms)
buzzer.play_melody(tones, tempo) -- tones = {{freq, dur}, ...}
buzzer.stop()
-- Глобальна таблиця notes: notes.C4, notes.A5, notes.REST ...
```

### wifi
```lua
wifi.connect(ssid, password)
wifi.disconnect()
wifi.get_local_ip()     -- повертає рядок "x.x.x.x"
wifi.get_status()
wifi.get_mac()
wifi.scan()             -- таблиця SSID
wifi.set_config(ip, gw, subnet, dns1, dns2)
```

### net (тільки TCP, UDP немає!)
```lua
local fd, err = net.connect(host, port [, timeout_ms])
net.send(fd, data_string)
local data, err = net.receive(fd [, max_bytes [, timeout_ms]])
net.close(fd)
-- Сервер:
local srv = net.listen(port [, backlog])
local client = net.accept(srv [, timeout_ms])
net.settimeout(fd, timeout_ms)
```

### util / misc
```lua
util.exit()
util.sleep(ms)
-- Є також: audio, http, httpserver, mqtt, i2c, spi, pwm, serial, sdcard, state, crypto, ws2812
```

## Де лежать програми

Lua-файли кладуться на SD-карту у папку `/apps/`. Завантажуються через меню KeiraOS.

**Why:** Офіційні джерела: config.h, controller.h, lualilka_*.cpp у github.com/lilka-dev/sdk та github.com/lilka-dev/keira
