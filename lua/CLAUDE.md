# lilka/lua — Lua-програми для Лілки (KeiraOS)

## Структура папок

| Папка        | Вміст                                      |
|--------------|--------------------------------------------|
| `apps/`      | Готові програми для заливки на пристрій    |
| `templates/` | Стартові шаблони (`tpl_*.lua`)             |
| `docs/`      | API-довідник, апаратна документація        |

Деплой-скрипти — у `../serialTerminal/`.

## Файли в apps/

| Файл           | Опис                                                    |
|----------------|---------------------------------------------------------|
| `channels.lua` | 4-канальний пульт: A/B/C/D → GPIO HIGH + TCP tally      |
| `adc_scope.lua`| Осцилоскоп: ADC на P6/P7/P8, бузер, freeze             |

## Деплой

```bash
# USB REPL (COM3):
python ../serialTerminal/_push_lua.py apps/channels.lua

# FTP (192.168.50.168) — всі не-шаблони з apps/:
python ../serialTerminal/_ftp_push.py

# FTP — конкретний файл:
python ../serialTerminal/_ftp_push.py channels.lua

# Тест REPL-з'єднання:
python ../serialTerminal/_test_repl.py
```

## Ключові обмеження KeiraOS

- **UDP немає** — тільки TCP через `net.connect()`
- `display.queue_draw()` **обов'язковий** наприкінці `lilka.draw()`
- ADC — тільки P6/P7/P8 (GPIO 14/13/12)
- GPIO піни розширювача: P3=48, P4=47(OUT), P5=21, P6=14, P7=13, P8=12
- `display.colors.white` **не існує** → `display.color565(255,255,255)`
- `math.max(a,b)` не підтримує 2 аргументи → `if a > b then a else b end`
- Повний API → `docs/lilka-reference.md`
