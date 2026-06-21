"""
_push_lua.py <file.lua>
Заливає Lua-файл на Лілку через USB REPL (Keira Live Lua).
"""
import serial, time, sys, os

PORT = 'COM3'
BAUD = 115200

if len(sys.argv) < 2:
    print("Використання: python _push_lua.py <file.lua>")
    sys.exit(1)

FILE = sys.argv[1]

# Якщо шлях відносний і файл не знайдено поряд — шукаємо в ../lua/apps/
if not os.path.isabs(FILE) and not os.path.exists(FILE):
    alt = os.path.join(os.path.dirname(os.path.abspath(__file__)),
                       '..', 'lua', 'apps', FILE)
    if os.path.exists(alt):
        FILE = alt

if not os.path.exists(FILE):
    print(f"Файл не знайдено: {FILE}")
    sys.exit(1)

with open(FILE, 'r', encoding='utf-8') as f:
    code = f.read()

print(f"Відправляю {os.path.basename(FILE)} ({len(code)} байт) -> {PORT}...")

s = serial.Serial(PORT, BAUD, timeout=2)
time.sleep(0.3)

# Keira Live Lua читає код до Ctrl+D
s.write(code.encode('utf-8'))
s.write(b'\x04')
s.flush()

time.sleep(0.5)
resp = s.read(500)
if resp:
    print("Response:", repr(resp))
else:
    print("(no response — ok, program started)")

s.close()
print("Готово!")
