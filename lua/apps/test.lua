function lilka.init()
    display.set_text_size(2)
end

function lilka.update(delta)
    local s = controller.get_state()
    if s.up.justPressed then util.exit() end
end

function lilka.draw()
    display.fill_screen(display.color565(255, 0, 255))

    display.set_cursor(20, 120)
    display.set_text_color(display.color565(255, 255, 255))
    display.print("Hello, Lilka!")

    display.queue_draw()
    util.sleep(4)
end
