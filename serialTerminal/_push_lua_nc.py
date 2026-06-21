"""
_push_lua_nc.py <file.lua>
Заливає Lua-файл на Лілку через TCP (без USB/UART).

Перед відправкою запусти на Лілці: apps/nc_receiver.lua
"""
import socket, sys, os, time

HOST    = "192.168.50.168"
PORT    = 9988
TIMEOUT = 15

if len(sys.argv) < 2:
    print("Використання: python _push_lua_nc.py <file.lua>")
    sys.exit(1)

FILE = sys.argv[1]

script_dir = os.path.dirname(os.path.abspath(__file__))
apps_dir   = os.path.normpath(os.path.join(script_dir, "..", "lua", "apps"))

if not os.path.isabs(FILE) and not os.path.exists(FILE):
    alt = os.path.join(apps_dir, FILE)
    if os.path.exists(alt):
        FILE = alt

if not os.path.exists(FILE):
    print(f"Файл не знайдено: {FILE}")
    sys.exit(1)

filename = os.path.basename(FILE)
with open(FILE, "r", encoding="utf-8") as f:
    code = f.read()

print(f"Відправляю {filename} ({len(code)} байт) -> {HOST}:{PORT} ...")

try:
    with socket.create_connection((HOST, PORT), timeout=TIMEOUT) as sock:
        # Протокол: перший рядок = ім'я файлу, далі — вміст, потім закриваємо
        payload = (filename + "\n" + code).encode("utf-8")
        sock.sendall(payload)
        sock.shutdown(socket.SHUT_WR)   # сигнал EOF

        resp = b""
        while True:
            chunk = sock.recv(256)
            if not chunk:
                break
            resp += chunk

    resp_str = resp.decode("utf-8", errors="replace").strip()
    if resp_str.startswith("OK"):
        print(f"OK: {resp_str}")
    else:
        print(f"Помилка від Лілки: {resp_str}")
        sys.exit(1)

except ConnectionRefusedError:
    print(f"З'єднання відхилено — чи запущено nc_receiver.lua на Лілці?")
    sys.exit(1)
except TimeoutError:
    print(f"Таймаут ({TIMEOUT}s) — перевір IP і чи запущено nc_receiver.lua")
    sys.exit(1)

print("Готово!")
