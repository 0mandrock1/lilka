# Lilka — Полна документація

Українська open-source ESP32-S3 DIY портативна консоль з Lua API.

**GitHub:** https://github.com/lilka-dev  
**Документація:** https://docs.lilka.dev  
**OS:** KeiraOS + Lua scripting

---

## Апаратура (Lilka v2)

### Мікроконтролер
- **ESP32-S3-WROOM-1-N16R8** з вбудованою пам'яттю
- **Дисплей:** 1.69" IPS LCD, 240×280 px, ST7789
- **Звук:** I2S DAC (MAX98357A) + GPIO buzzer
- **Сховище:** microSD карта, WiFi, BLE
- **Живлення:** Li-Po акумулятор

### Кнопки (GPIO)

| Назва   | GPIO | Назва   | GPIO |
|---------|------|---------|------|
| UP      | 38   | A       | 5    |
| DOWN    | 41   | B       | 6    |
| LEFT    | 39   | C       | 10   |
| RIGHT   | 40   | D       | 9    |
| SELECT  | 0    | START   | 4    |

### Інші GPIO
- **Buzzer:** GPIO 11
- **Battery ADC:** GPIO 3
- **Sleep:** GPIO 46
- **Display SPI:** SCK 18, MOSI 17, MISO 8, DC 15, CS 7
- **Audio I2S:** BCLK 42, DOUT 2, LRCK 1

### Expansion Connector (ADC-capable)
| Назва | GPIO | ADC канал |
|-------|------|-----------|
| P3    | GPIO 48 | — |
| P4    | GPIO 47 | — |
| P5    | GPIO 21 | — |
| P6    | GPIO 14 | ADC2_3 |
| P7    | GPIO 13 | ADC2_2 |
| P8    | GPIO 12 | ADC2_1 |

---

## Програмна структура

### Основні функції (обов'язково!)

```lua
function lilka.init()
    -- Викликається один раз при старті
    -- Ініціалізуй GPIO, дисплей, стан
end

function lilka.update(delta)
    -- Викликається ~30 FPS
    -- delta = час кадру в секундах
    -- Обробляй вхід, оновлюй логіку
end

function lilka.draw()
    -- Викликається після update()
    -- Малюй на дисплеї
    -- ОБОВ'ЯЗКОВО: display.queue_draw() наприкінці!
end
```

---

## API Довідник

### controller — Кнопки

```lua
local s = controller.get_state()
```

Кожна кнопка має три поля:
- `.pressed` — кнопка зараз утримується
- `.justPressed` — кнопка щойно натиснута (цей кадр)
- `.justReleased` — кнопка щойно відпущена (цей кадр)

**Доступні кнопки:**
- `s.up`, `s.down`, `s.left`, `s.right`
- `s.a`, `s.b`, `s.c`, `s.d`
- `s.select`, `s.start`
- `s.any` — будь-яка кнопка

**Приклад:**
```lua
function lilka.update(delta)
    local s = controller.get_state()
    
    if s.a.justPressed then
        print("A натиснута!")
    end
    
    if s.start.pressed then
        print("START утримується")
    end
    
    if s.select.justReleased then
        print("SELECT отпущена!")
    end
end
```

---

### display — Дисплей (240×280)

#### Основні константи
```lua
display.width   -- 240
display.height  -- 280
```

#### Очищення і фон
```lua
display.fill_screen(color)  -- заповнити весь екран
```

#### Примітиви
```lua
display.fill_rect(x, y, width, height, color)   -- заповнений прямокутник
display.draw_rect(x, y, width, height, color)   -- контур прямокутника
display.draw_line(x1, y1, x2, y2, color)        -- лінія (якщо реалізовано)
display.draw_circle(x, y, radius, color)        -- контур кола
display.fill_circle(x, y, radius, color)        -- заповнене коло
display.draw_pixel(x, y, color)                 -- один піксель
```

#### Текст
```lua
display.set_cursor(x, y)              -- позиція для наступного тексту
display.set_text_size(n)              -- розмір шрифту (1, 2, 3...)
display.set_text_color(color)         -- колір тексту
display.set_text_bg_color(color)      -- колір фону тексту
display.print("text")                 -- вивести текст
display.print(123)                    -- числа теж працюють
```

#### Кольори
```lua
-- RGB565 через функцію
color = display.color565(r, g, b)     -- r,g,b ∈ 0-255

-- Або готові константи
display.colors.black
display.colors.white
display.colors.red
display.colors.green
display.colors.blue
display.colors.cyan
display.colors.magenta
display.colors.yellow
-- і інші...
```

#### Обов'язково!
```lua
display.queue_draw()  -- НАПРИКІНЦІ lilka.draw()
```

**Приклад:**
```lua
function lilka.draw()
    display.fill_screen(display.color565(10, 10, 20))
    
    display.set_cursor(50, 50)
    display.set_text_size(2)
    display.set_text_color(display.color565(255, 255, 255))
    display.print("Hello")
    
    display.fill_rect(100, 100, 50, 30, display.colors.red)
    
    display.queue_draw()
end
```

---

### gpio — GPIO Входи/Виходи

#### Конфігурація
```lua
gpio.set_mode(pin, mode)
-- mode: gpio.INPUT / gpio.OUTPUT / gpio.INPUT_PULLUP / gpio.INPUT_PULLDOWN
```

#### Цифровий I/O
```lua
gpio.write(pin, value)  -- значення: gpio.HIGH або gpio.LOW
local val = gpio.read(pin)  -- повертає 0 або 1
```

#### Аналоговий вхід (ADC)
```lua
local value = gpio.analog_read(pin)  -- 0..4095 (12-бітний ADC)

-- Переведення в напругу (при 3.3V)
local voltage = (value / 4095) * 3.3
```

**Приклад:**
```lua
function lilka.init()
    gpio.set_mode(14, gpio.INPUT)  -- P6 як вхід
end

function lilka.update(delta)
    local adc_val = gpio.analog_read(14)
    print("ADC: " .. adc_val)
end
```

---

### buzzer — Звук

#### Прості тони
```lua
buzzer.play(frequency)              -- грає тон (Hz)
buzzer.play(frequency, duration_ms) -- тон з тривалістю
buzzer.stop()                       -- зупинити звук
```

#### Мелодії
```lua
local tones = {
    {notes.C4, 500},  -- 500 ms
    {notes.D4, 500},
    {notes.E4, 500}
}
buzzer.play_melody(tones, tempo)
```

**Таблиця нот:** `notes.C4`, `notes.D4`, `notes.E4`, `notes.F4`, `notes.G4`, `notes.A4`, `notes.B4`, `notes.REST` (тиша), тощо

**Приклад:**
```lua
function lilka.update(delta)
    if controller.get_state().a.justPressed then
        buzzer.play(440, 200)  -- A4, 200ms
    end
end
```

---

### wifi — Мережа WiFi

```lua
wifi.connect(ssid, password)        -- підключитися до мережі
wifi.disconnect()                   -- відключитися
local ip = wifi.get_local_ip()      -- отримати IP ("x.x.x.x")
wifi.get_status()                   -- стан підключення
wifi.get_mac()                      -- MAC адреса
local networks = wifi.scan()        -- скан доступних мереж
wifi.set_config(ip, gateway, subnet, dns1, dns2)  -- статична конфіг
```

**Приклад:**
```lua
function lilka.init()
    wifi.connect("MyNetwork", "password123")
    local ip = wifi.get_local_ip()
    print("IP: " .. ip)
end
```

---

### net — TCP мережа (только TCP, без UDP!)

#### Клієнт
```lua
local fd, err = net.connect(host, port [, timeout_ms])
-- fd: file descriptor (nil якщо помилка)
-- host: IP рядок, наприклад "192.168.1.100"
-- port: порт, наприклад 9577
-- timeout_ms: таймаут в мс (за замовчуванням 5000)

net.send(fd, data_string)           -- відправити дані
local data, err = net.receive(fd [, max_bytes [, timeout_ms]])  -- отримати дані
net.close(fd)                       -- закрити з'єднання

net.settimeout(fd, timeout_ms)      -- змінити таймаут
```

#### Сервер
```lua
local srv = net.listen(port [, backlog])     -- створити слухач
local client = net.accept(srv [, timeout_ms]) -- прийняти клієнта
```

**Приклад (TCP пінгер):**
```lua
local HOST = "192.168.1.100"
local PORT = 9577
local fd = nil

function lilka.init()
    fd = net.connect(HOST, PORT, 800)
    if fd then
        print("Connected!")
    else
        print("Failed to connect")
    end
end

function lilka.update(delta)
    if controller.get_state().a.justPressed then
        if fd then
            net.send(fd, "48\n")
        end
    end
end
```

---

### util — Утиліти

```lua
util.exit()              -- вихід з програми
util.sleep(milliseconds) -- пауза
```

### Інші модулі
- **audio** — продвинуте управління звуком
- **http** — HTTP клієнт
- **httpserver** — HTTP сервер
- **mqtt** — MQTT протокол
- **i2c** — I2C інтерфейс
- **spi** — SPI інтерфейс
- **pwm** — PWM (ШІМ)
- **serial** — UART
- **sdcard** — робота з SD-картою
- **state** — збереження стану
- **crypto** — криптографія
- **ws2812** — RGB LED (NeoPixel)

---

## Розміщення програм

Lua-файли кладуться на SD-карту в папку `/apps/`.  
Завантажуються через меню KeiraOS.

---

## Частові помилки й спостереження

### Помилки
1. **`display.colors.white` не існує!** → Використовуй `display.color565(255, 255, 255)`
2. **`display.set_text_bg_color()` не існує!** → Щоб "затерти" старий текст — малюй `fill_rect` фонового кольору поверх зони перед виводом нового тексту
3. **`display.draw_line()` не приймає колір** → Використовуй `display.fill_rect()` чи малюй пікселями
4. **`math.min()/max()` тільки 1 аргумент** → Використовуй `if a > b then a else b end`
5. **`controller.get_state()` — динамічний доступ `s[key]` не працює** → Тільки явний `s.a`, `s.b`, `s.c`...
6. **Кнопки:** Використовуй `.justPressed`, не `== true`
7. **Не забувай `display.queue_draw()`** в кінці `lilka.draw()`

### Оптимізація продуктивності
- Максимум ~100-150 `fill_rect()` на кадр
- Уникай циклів з малюванням
- Для графіків: беж кожну 3-ту точку замість кожної
- Видали допоміжні елементи (сітки, підказки)

---

**Остання оновка:** 2026-06-19
