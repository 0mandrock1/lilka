# lilka

Lua apps, templates and deploy scripts for the **Lilka** — the Ukrainian ESP32-S3 DIY handheld
running KeiraOS. This was my working repo for the device before the tooling moved into
[lilka-helper](https://github.com/0mandrock1/lilka-helper) (agent skill + reference) and
[lilka-vscode](https://github.com/0mandrock1/lilka-vscode) (editor integration).

> **Archived.** Superseded by the two repos above. Kept for the apps and the hardware notes.

## Layout

| Folder | Contents |
|---|---|
| `lua/apps/` | Finished apps: `adc_scope` (three-channel ADC oscilloscope on the expansion pins, with freeze and buzzer feedback), `channels`, `keyboard`, `uart_terminal`, `nc_receiver`, `test` |
| `lua/templates/` | Starting points: minimal, buttons, graphics, GPIO, network |
| `lua/docs/` | API reference, hardware notes, and the prompt that became the lilka-helper skill |
| `serialTerminal/` | Python deploy scripts — FTP push, USB REPL push, REPL smoke test |

## Deploying

```bash
python serialTerminal/_ftp_push.py                     # push every app over FTP
python serialTerminal/_push_lua.py lua/apps/channels.lua   # push one file over USB REPL
python serialTerminal/_test_repl.py                    # check the serial link
```

## Hardware (Lilka v2)

ESP32-S3-WROOM-1-N16R8 · 1.69" 240×280 IPS (ST7789) · D-pad + A/B/C/D + SELECT/START ·
I2S DAC plus a buzzer on GPIO 11 · expansion pins P3=48, P4=47, P5=21, P6/P7/P8=14/13/12 (ADC) ·
WiFi with TCP only — there is no UDP in the Lua API.

Full API notes live in `lua/docs/lilka-reference.md`.
