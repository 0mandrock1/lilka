-- tpl_buttons.lua
-- Шаблон: обробка кнопок + проста state-машина.

local STATES = {"IDLE", "ACTION_A", "ACTION_B", "MENU"}
local state  = 1
local msg    = ""

local function set_state(s)
    state = s
    msg   = STATES[s]
end

function lilka.init()
    display.set_text_size(1)
    set_state(1)
end

function lilka.update(delta)
    local s = controller.get_state()

    if s.a.justPressed     then set_state(2) end
    if s.b.justPressed     then set_state(3) end
    if s.select.justPressed then set_state(4) end
    if s.up.justPressed    then util.exit()  end
end

function lilka.draw()
    display.fill_screen(display.color565(10, 10, 20))

    -- Заголовок
    display.set_text_size(2)
    display.set_cursor(10, 20)
    display.set_text_color(display.colors.cyan)
    display.print("STATE:")

    -- Поточний стан
    display.set_text_size(3)
    display.set_cursor(10, 60)
    display.set_text_color(display.color565(255, 255, 255))
    display.print(msg)

    -- Кнопки-підказки
    display.set_text_size(1)
    display.set_cursor(4, display.height - 12)
    display.set_text_color(display.color565(60, 60, 60))
    display.print("[A] [B] [SEL] state   [UP] exit")

    display.queue_draw()
end
