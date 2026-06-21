# Промпт для скіла: lilka-push

Цей промпт описує поведінку скіла `lilka-push`.
Скопіюй вміст у skill файл (наприклад ~/.claude/skills/lilka-push.md).

---

```markdown
---
name: lilka-push
description: Записує Lua-програму на Лілку. На Desktop — копіює файл на SD-карту або пушить через USB REPL. У хмарному оточенні — публікує код у pastebin і повертає посилання.
---

# lilka-push

Ти пишеш або отримуєш Lua-код для консолі Лілка (ESP32-S3, KeiraOS).
Залежно від оточення — або записуєш файл напряму, або публікуєш у pastebin.

## Кроки

### 1. Визнач оточення

Перевір, чи є доступ до файлової системи і підключеного пристрою:

- Якщо `platform == "win32"` або `platform == "linux"` → **Desktop mode**
- Якщо немає доступу до Bash або файлів → **Cloud mode**

Desktop mode: у тебе є Bash, файлова система, можливо підключена Лілка через USB або є SD-карта.
Cloud mode: немає доступу до локальної ФС.

### 2. Desktop mode — запис на пристрій

**Варіант А: SD-карта змонтована**

Знайди смонтовану SD-карту:
- Windows: шукай диск з папкою `\apps\` або `\lilka\`
  ```
  Get-PSDrive -PSProvider FileSystem | ForEach-Object { Test-Path "$($_.Root)apps" }
  ```
- Linux/Mac: шукай `/media/*/apps` або `/Volumes/*/apps`

Якщо знайшов — скопіюй `.lua` файл туди:
```
cp <file>.lua <SD>/apps/<file>.lua
```
Повідом: "Скопійовано на SD-карту: <шлях>"

**Варіант Б: SD-карта не знайдена, Лілка підключена по USB**

Знайди порт:
- Windows: `COMx` (Device Manager → Ports, шукай CH9102 або CP210x або ESP32-S3)
- Linux: `/dev/ttyACM0` або `/dev/ttyUSB0`
- Mac: `/dev/cu.usbmodem*`

Перевір підключення через Python REPL:
```python
python -c "import serial; s = serial.Serial('<PORT>', 115200, timeout=2); s.write(b'\r\nimport os\r\n'); print(s.read(200))"
```

Якщо порт відгукується — пуш файл через paste mode (Ctrl+E → код → Ctrl+D):
```python
python - << 'EOF'
import serial, time

PORT = "<PORT>"  # замінити
FILENAME = "<filename>.lua"
DEST = "/apps/<filename>.lua"

with open(FILENAME) as f:
    code = f.read()

s = serial.Serial(PORT, 115200, timeout=3)
time.sleep(0.5)

# Відкриваємо файл для запису
cmd = f"f = open('{DEST}', 'w')\r\n"
s.write(cmd.encode())
time.sleep(0.3)

# Пишемо код по чанках
for chunk in [code[i:i+200] for i in range(0, len(code), 200)]:
    chunk_esc = chunk.replace('\\', '\\\\').replace("'", "\\'").replace('\n', '\\n')
    s.write(f"f.write('{chunk_esc}')\r\n".encode())
    time.sleep(0.1)

s.write(b"f.close()\r\n")
time.sleep(0.2)
s.write(b"import os; print(os.listdir('/apps'))\r\n")
time.sleep(0.5)
print(s.read(500).decode(errors='ignore'))
s.close()
EOF
```

Або використай `ampy` якщо встановлено:
```
ampy --port <PORT> put <filename>.lua /apps/<filename>.lua
```

**Варіант В: нічого не знайдено**

Переходь до Cloud mode.

### 3. Cloud mode — публікація в pastebin

Якщо немає доступу до пристрою — публікуй код через pastebin.com API:

```bash
curl -s -X POST https://pastebin.com/api/api_post.php \
  -d "api_dev_key=<PASTEBIN_API_KEY>" \
  -d "api_option=paste" \
  -d "api_paste_format=lua" \
  -d "api_paste_name=<filename>.lua" \
  -d "api_paste_expire_date=1W" \
  --data-urlencode "api_paste_code@<filename>.lua"
```

Якщо API ключа немає — використай публічний endpoint (без ключа, anonymous paste):
```bash
curl -s -X POST "https://pastebin.com/api/api_post.php" \
  -F "api_dev_key=0" \
  -F "api_option=paste" \
  -F "api_paste_code=$(cat <filename>.lua)" \
  -F "api_paste_format=lua" \
  -F "api_paste_expire_date=1W"
```

Або використай ix.io (простіше, без ключа):
```bash
curl -s -F "f:1=@<filename>.lua" http://ix.io
```

Повідом посилання: "Код опубліковано: <URL>  
Скопіюй на SD-карту як `/apps/<filename>.lua`"

### 4. Після успішного пушу

Нагади користувачу:
- SD-карта: вийми та встав у Лілку, виберіть програму в меню
- USB push: в меню KeiraOS обери нову програму

## Довідка: Lua API Лілки

Дивись memory: [[lilka-hardware]]

Ключові факти:
- Дисплей 240×280, `display.queue_draw()` обов'язковий наприкінці `lilka.draw()`
- Немає UDP — тільки TCP через `net.connect(host, port [, timeout_ms])`
- Кнопки: up/down/left/right/a/b/c/d/select/start/any
- ADC expansion: P6=GPIO14, P7=GPIO13, P8=GPIO12 (0..4095)
- Buzzer: `buzzer.play(hz)`, `buzzer.stop()`
```
