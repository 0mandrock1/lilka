# lilka — ESP32-S3 ігрова консоль

Проект базується на [Лілці](https://github.com/lilka-dev) — українській DIY консолі на ESP32-S3-WROOM з KeiraOS.

## Структура репозиторію

| Папка             | Вміст                                              |
|-------------------|----------------------------------------------------|
| `lua/`            | Lua-програми для KeiraOS + шаблони + документація  |
| `serialTerminal/` | Python-скрипти для деплою (USB REPL + FTP)         |

## Швидкий старт

```bash
# Залити всі програми через FTP:
python serialTerminal/_ftp_push.py

# Залити один файл через USB:
python serialTerminal/_push_lua.py lua/apps/channels.lua

# Тест REPL:
python serialTerminal/_test_repl.py
```

## Апаратура (Лілка v2)

- **MCU:** ESP32-S3-WROOM-1-N16R8
- **Дисплей:** 1.69" IPS 240×280 (ST7789)
- **Кнопки:** UP/DOWN/LEFT/RIGHT, A/B/C/D, SELECT/START
- **Звук:** I2S DAC + buzzer (GPIO 11)
- **Expansion:** P3=GPIO48, P4=GPIO47, P5=GPIO21, P6=GPIO14(ADC), P7=GPIO13(ADC), P8=GPIO12(ADC)
- **Мережа:** WiFi (тільки TCP, без UDP)

Повна API-документація: `lua/docs/lilka-reference.md`
