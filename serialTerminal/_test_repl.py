"""
_test_repl.py
Тест з'єднання з Keira Live Lua REPL через COM3.
Відправляє простий Lua-код і перевіряє відповідь.
"""
import serial, time

PORT = 'COM3'
BAUD = 115200

print(f"Підключення до {PORT}...")
s = serial.Serial(PORT, BAUD, timeout=3)
time.sleep(0.5)

# Ctrl+C — перервати поточну програму (якщо є)
s.write(b'\x03')
time.sleep(0.3)
s.read(200)  # очистити буфер

# Надіслати простий Lua print і Ctrl+D
lua_test = 'print("REPL:OK")\n'
s.write(lua_test.encode('utf-8'))
s.write(b'\x04')
s.flush()

time.sleep(1.0)
resp = s.read(500)
s.close()

print("Response:", repr(resp))

if b'REPL:OK' in resp or b'OK' in resp:
    print("[OK] REPL відповідає")
else:
    print("[WARN] відповідь не містить очікуваного — перевір порт або стан пристрою")
