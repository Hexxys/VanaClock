--[[
* vanaclock - Copyright (c) 2026
* Slash command handling (/vc and /vanaclock).
--]]

local chat = require('chat');

local commands = {};

local function PrintMsg(msg)
    print(chat.header(addon.name):append(chat.message(msg)));
end

local function PrintErr(msg)
    print(chat.header(addon.name):append(chat.error(msg)));
end

function commands.PrintHelp(isError)
    if (isError) then
        print(chat.header(addon.name):append(chat.error('Invalid syntax. Use ')):append(chat.success('/vc help')));
    else
        PrintMsg('Available commands (/vc or /vanaclock):');
    end

    local cmds = {
        { '/vc', 'Toggles the configuration window.' },
        { '/vc (lock | unlock)', 'Locks or unlocks clock drag positioning.' },
        { '/vc (hide | show)', 'Hides or shows the clock widget.' },
        { '/vc pos <x> <y>', 'Moves the clock to exact screen coordinates.' },
        { '/vc reset [all]', 'Resets clock position (or all settings with "all").' },
        { '/vc add <name> <utc_offset>', 'Adds or updates a custom timezone clock.' },
        { '/vc del <name>', 'Removes a custom timezone clock.' },
        { '/vc clear', 'Removes all custom timezone clocks.' },
        { '/vc (save | reload)', 'Saves or reloads settings from disk.' },
    };

    for _, v in ipairs(cmds) do
        print(chat.header(addon.name)
            :append(chat.error('Usage: '))
            :append(chat.message(v[1] .. ' - '))
            :append(chat.color1(6, v[2])));
    end
end

function commands.Handle(e, cfg, display, configgui, callbacks)
    local args = e.command:args();
    if (#args == 0) then
        return;
    end
    local cmd0 = args[1]:lower();
    if (cmd0 ~= '/vc' and cmd0 ~= '/vanaclock') then
        return;
    end

    e.blocked = true;

    if (#args == 1) then
        configgui.Toggle();
        return;
    end

    local sub = args[2]:lower();

    if (sub == 'help') then
        commands.PrintHelp(false);
        return;
    elseif (sub == 'lock') then
        cfg.locked = true;
        callbacks.save();
        PrintMsg('Clock position locked.');
        return;
    elseif (sub == 'unlock') then
        cfg.locked = false;
        callbacks.save();
        PrintMsg('Clock position unlocked. Left-click and drag to move.');
        return;
    elseif (sub == 'hide') then
        display.manual_hide = true;
        PrintMsg('Clock hidden. Use /vc show to display it again.');
        return;
    elseif (sub == 'show') then
        display.manual_hide = false;
        cfg.visible = true;
        callbacks.save();
        PrintMsg('Clock shown.');
        return;
    elseif (sub == 'pos' or sub == 'position') and (#args >= 4) then
        local x = tonumber(args[3]);
        local y = tonumber(args[4]);
        if (x == nil or y == nil) then
            PrintErr('Usage: /vc pos <x> <y>');
            return;
        end
        cfg.position.x = math.floor(x + 0.5);
        cfg.position.y = math.floor(y + 0.5);
        callbacks.apply_pos();
        callbacks.save();
        PrintMsg(string.format('Clock position set to (%d, %d).', cfg.position.x, cfg.position.y));
        return;
    elseif (sub == 'reset') then
        if (args[3] ~= nil and args[3]:lower() == 'all') then
            callbacks.reset_all();
            PrintMsg('All settings reset to defaults.');
        else
            callbacks.reset_pos();
            PrintMsg('Clock position reset to default.');
        end
        return;
    elseif (sub == 'add') and (#args >= 4) then
        local name = args[3];
        local offset = tonumber(args[4]);
        if (name == nil or #name == 0 or offset == nil) then
            PrintErr('Usage: /vc add <name> <utc_offset>');
            return;
        end
        local updated = callbacks.add_clock(name, offset);
        if (updated) then
            PrintMsg(string.format('Updated clock "%s" (UTC%+.2f).', name, offset));
        else
            PrintMsg(string.format('Added clock "%s" (UTC%+.2f).', name, offset));
        end
        return;
    elseif (sub == 'del' or sub == 'delete' or sub == 'rem' or sub == 'remove') and (#args >= 3) then
        local removed = callbacks.remove_clock(args[3]);
        if (removed) then
            PrintMsg(string.format('Removed clock "%s".', args[3]));
        else
            PrintErr(string.format('No clock named "%s" found.', args[3]));
        end
        return;
    elseif (sub == 'clear') then
        cfg.clocks = T{};
        callbacks.save();
        PrintMsg('Removed all custom timezone clocks.');
        return;
    elseif (sub == 'save') then
        callbacks.save();
        PrintMsg('Settings saved.');
        return;
    elseif (sub == 'reload' or sub == 'rl') then
        callbacks.reload();
        PrintMsg('Settings reloaded.');
        return;
    end

    commands.PrintHelp(true);
end

return commands;
