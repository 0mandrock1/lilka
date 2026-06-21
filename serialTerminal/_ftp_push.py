"""
_ftp_push.py [file.lua ...]
Заливає Lua-файли на Лілку через FTP -> /apps/

Без аргументів: заливає всі *.lua з ../lua/apps/ (крім tpl_*.lua).
З аргументами: заливає вказані файли.
"""
import ftplib, sys, os

HOST = '192.168.50.168'
USER = 'lilka'
PASS = '50w2h1'

script_dir = os.path.dirname(os.path.abspath(__file__))
apps_dir   = os.path.normpath(os.path.join(script_dir, '..', 'lua', 'apps'))

if len(sys.argv) > 1:
    files = []
    for arg in sys.argv[1:]:
        if os.path.isabs(arg) or os.path.exists(arg):
            files.append(os.path.abspath(arg))
        else:
            files.append(os.path.join(apps_dir, arg))
else:
    files = [
        os.path.join(apps_dir, f)
        for f in sorted(os.listdir(apps_dir))
        if f.endswith('.lua') and not f.startswith('tpl_')
    ]

if not files:
    print("Нічого завантажувати")
    sys.exit(1)

print(f"Підключення до {HOST}...")
ftp = ftplib.FTP()
ftp.connect(HOST, 21, timeout=15)
ftp.login(USER, PASS)
ftp.set_pasv(True)
print("PWD:", ftp.pwd())

try:
    ftp.cwd('apps')
    print("CWD /apps: OK")
except Exception:
    try:
        ftp.mkd('apps')
        ftp.cwd('apps')
        print("Створено /apps")
    except Exception as e:
        print("Помилка /apps:", e)

for fpath in files:
    if not os.path.exists(fpath):
        print(f"  [пропуск] не знайдено: {fpath}")
        continue
    fname = os.path.basename(fpath)
    print(f"\nЗаливаю {fname}...")
    with open(fpath, 'rb') as f:
        resp = ftp.storbinary(f'STOR {fname}', f)
    print(f"  {resp}")

print("\nВміст /apps:")
ftp.dir()
ftp.close()
print("\nГотово!")
