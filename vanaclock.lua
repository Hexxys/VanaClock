--[[
* VanaClock - Copyright (c) 2026
* Configurable Vana'diel & Earth clock HUD addon for Ashita v4.
--]]

addon.name      = 'vanaclock';
addon.author    = 'Hexxys';
addon.version   = '1.1.0';
addon.desc      = 'Configurable frameless ImGui Vana\'diel time, elemental day, moon phase, countdown, and Earth clock HUD.';
addon.link      = 'https://github.com/Hexxys/VanaClock';

require('common');

local settings  = require('settings');
local arrangement = require('arrangement');
local vanatime  = require('vanatime');
local display   = require('display');
local configgui = require('configgui');
local commands  = require('commands');

local default_settings = T{
    visible                   = true,
    locked                    = false,
    click_through_when_locked = false,
    layout                    = 'vertical',
    arrangement               = T{},
    separator                 = ' | ',
    compact_labels            = false,

    -- Display toggles
    show_vana_time            = true,
    vana_24h                  = true,
    show_vana_date            = false,
    combine_date_time         = false,
    show_vana_day             = true,
    color_elemental_day       = true,
    show_moon_phase           = true,
    show_moon_percent         = true,
    highlight_moon_extremes   = true,
    show_next_day             = false,
    show_next_full_moon       = false,
    show_next_new_moon        = false,
    show_local_time           = true,
    show_custom_clocks        = true,

    -- Earth clocks
    earth_format              = '%I:%M:%S %p',
    clocks                    = T{},

    -- Appearance
    font_scale                = 1.0,
    bg_alpha                  = 0.65,
    padding_x                 = 8,
    padding_y                 = 6,
    rounding                  = 4,
    show_border               = true,
    colors                    = T{
        text       = T{ 1.00, 1.00, 1.00, 1.00 },
        label      = T{ 0.78, 0.82, 0.88, 1.00 },
        background = T{ 0.06, 0.07, 0.09, 1.00 },
        rule       = T{ 0.58, 0.68, 0.78, 0.75 },
        border     = T{ 0.35, 0.40, 0.50, 0.80 },
    },

    -- Position
    position                  = T{
        x = 180,
        y = 20,
    },

    -- Hide UI conditions
    hide_while_zoning         = true,
    hide_while_cutscene       = true,
    hide_while_map            = true,
    hide_while_chat           = false,
};

local state = {
    settings = settings.load(default_settings),
};

local function EnsureSettingsStructure(s)
    if (type(s.position) ~= 'table') then
        s.position = T{ x = default_settings.position.x, y = default_settings.position.y };
    end
    if (type(s.colors) ~= 'table') then
        s.colors = default_settings.colors:copy(true);
    end
    if (type(s.clocks) ~= 'table') then
        s.clocks = T{};
    end
    if (type(s.colors.rule) ~= 'table') then
        s.colors.rule = default_settings.colors.rule:copy(true);
    end
    s.arrangement = arrangement.Order(s);
end
EnsureSettingsStructure(state.settings);

local callbacks = {};

function callbacks.save()
    state.settings.arrangement = arrangement.Order(state.settings);
    display.Invalidate();
    settings.save();
end

function callbacks.reload()
    settings.reload();
    display.RequestPositionApply();
end

function callbacks.apply_pos()
    display.RequestPositionApply();
end

function callbacks.reset_pos()
    state.settings.position.x = default_settings.position.x;
    state.settings.position.y = default_settings.position.y;
    display.RequestPositionApply();
    callbacks.save();
end

function callbacks.reset_all()
    settings.reset();
    EnsureSettingsStructure(state.settings);
    display.RequestPositionApply();
    callbacks.save();
end

function callbacks.add_clock(name, offset)
    local lower = name:lower();
    for _, entry in ipairs(state.settings.clocks) do
        if (type(entry) == 'table' and type(entry.name) == 'string' and entry.name:lower() == lower) then
            entry.offset = offset;
            callbacks.save();
            return true;
        end
    end
    table.insert(state.settings.clocks, T{ name = name, offset = offset });
    callbacks.save();
    return false;
end

function callbacks.remove_clock(name)
    local lower = name:lower();
    for idx, entry in ipairs(state.settings.clocks) do
        if (type(entry) == 'table' and type(entry.name) == 'string' and entry.name:lower() == lower) then
            table.remove(state.settings.clocks, idx);
            callbacks.save();
            return true;
        end
    end
    return false;
end

settings.register('settings', 'settings_update', function (s)
    if (s ~= nil) then
        state.settings = s;
        EnsureSettingsStructure(state.settings);
    end
    configgui.ResetDrafts();
    display.RequestPositionApply();
    callbacks.save();
end);

ashita.events.register('load', 'vanaclock_load_cb', function ()
    vanatime.Init();
    display.InitPointers();
    display.RequestPositionApply();
end);

ashita.events.register('unload', 'vanaclock_unload_cb', function ()
    display.FlushPosition(callbacks.save);
end);

ashita.events.register('command', 'vanaclock_command_cb', function (e)
    commands.Handle(e, state.settings, display, configgui, callbacks);
end);

ashita.events.register('d3d_present', 'vanaclock_present_cb', function ()
    display.Render(state.settings, callbacks.save, configgui.Open, callbacks.reset_pos);
    configgui.Render(state.settings, callbacks);
end);
