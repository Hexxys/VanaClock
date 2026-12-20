-- Run from the addon root with luajit tests/arrange.lua.
local action, id, y, saves = {}, nil, 0, 0;
local lines, dividers, separators = 0, 0, 0;
local function noop() end
local function yes() return true; end
local function height() return 20; end
local function drawLine(_, a, b, color, thickness)
    if (thickness == 1) then
        assert(a[1] == b[1] and b[2] - a[2] == 20);
        lines = lines + 1;
    else
        assert(a[2] == b[2]);
    end
end
local im = {
    Begin = yes, End = noop, BeginTabBar = yes, EndTabBar = noop, EndTabItem = noop,
    BeginTabItem = function(label) return label:match('^Arrange'); end,
    BeginChild = yes, EndChild = noop, IsWindowHovered = yes,
    SetNextWindowSizeConstraints = noop, SetNextWindowPos = noop, SetNextWindowBgAlpha = noop,
    PushStyleColor = noop, PopStyleColor = noop, PushStyleVar = noop, PopStyleVar = noop,
    TextUnformatted = noop, AlignTextToFramePadding = noop, SameLine = noop, Dummy = noop,
    PushClipRect = noop, PopClipRect = noop, IsItemHovered = noop, GetScrollY = function() return 0; end,
    GetFrameHeight = height, GetTextLineHeight = height, GetFontSize = function() return 14; end,
    GetContentRegionAvail = function() return 410, 200; end,
    CalcTextSize = function(s) return #s * 7, 14; end,
    GetWindowDrawList = function() return { AddLine = drawLine }; end,
    GetColorU32 = function(c) assert(c); return 1; end,
    GetCursorScreenPos = function() return 0, y; end,
    PushID = function(key) id = key; end,
    PopID = function() id = nil; y = y + 25; end,
    IsMouseDown = function() return action.drag ~= nil; end,
    IsMouseDragging = yes, IsItemActive = function() return id == action.drag; end,
    GetMousePos = function() return 20, action.mouse or 10; end,
    Button = function(label) return label == action.button and id == action.id; end,
    Checkbox = function(label) return label == 'Rule after' and id == action.rule; end,
    TextColored = function(_, s) if (s == ' | ') then separators = separators + 1; end end,
    Separator = function() dividers = dividers + 1; end,
};
package.loaded.imgui = im;
for _, flag in ipairs({'NoDecoration','AlwaysAutoResize','NoSavedSettings','NoFocusOnAppearing','NoNav','NoMove','NoInputs'}) do
    _G['ImGuiWindowFlags_' .. flag] = 0;
end
local arrangement = require('arrangement');
local display = require('display');
local gui = require('configgui');
local cfg = {
    clocks = { { name = 'JST', offset = 9 }, { name = 'UTC', offset = 0 } },
    show_vana_time = true, show_local_time = true, show_custom_clocks = true,
    show_moon_percent = true, layout = 'vertical', font_scale = 1, earth_format = '%H:%M',
    colors = { background = {0,0,0}, rule = {1,1,1,1} }, position = { x = 4, y = 7 },
    locked = true, click_through_when_locked = true,
};
local function save()
    saves = saves + 1;
    cfg.arrangement = arrangement.Order(cfg);
    display.Invalidate();
end
local function frame(input)
    action, y = input, 0;
    gui.Render(cfg, {save = save});
end
local function order(expected)
    local ids = {};
    for i, row in ipairs(display.GetSegments(cfg, 12345)) do ids[i] = row.id; end
    assert(table.concat(ids, ' ') == expected, table.concat(ids, ' '));
end
local function hud()
    dividers, lines, separators = 0, 0, 0;
    display.ShouldHide = function() return false; end
    display.Render(cfg, save);
end
order('time moon local clock:jst clock:utc');
cfg.arrangement = arrangement.Order(cfg);
gui.Open();
frame({rule='moon'});
hud();
assert(dividers == 1 and lines == 0);
cfg.layout = 'horizontal';
hud();
assert(lines == 1 and dividers == 0 and separators == 3);
frame({button='Up',id='moon'});
order('moon time local clock:jst clock:utc');
assert(cfg.arrangement[1].rule and cfg.arrangement[2].id == 'date');
frame({button='Down',id='moon'});
local before = saves;
frame({drag='moon',mouse=110});
assert(saves == before);
frame({mouse=110});
assert(saves == before + 1);
order('time local clock:jst clock:utc moon');
hud();
assert(lines == 0 and separators == 4);
frame({drag='clock:utc',mouse=10});
frame({mouse=10});
order('clock:utc time local clock:jst moon');
frame({drag='time',mouse=30});
frame({mouse=500});
order('clock:utc time local clock:jst moon');
cfg.show_vana_date, cfg.combine_date_time = true, true;
cfg.clocks[2].offset = 5.75;
save();
order('clock:utc time local clock:jst moon');
cfg.combine_date_time, cfg.compact_labels = false, true;
save();
order('clock:utc date time local clock:jst moon');
cfg.show_custom_clocks = false;
save();
order('date time local moon');
cfg.show_custom_clocks = true;
table.remove(cfg.clocks, 2);
save();
order('date time local clock:jst moon');
table.insert(cfg.clocks, {name='UTC',offset=0});
save();
order('date time local clock:jst moon clock:utc');
hud();
assert(lines == 1);
frame({button='Reset Order and Rules'});
order('time date moon local clock:jst clock:utc');
hud();
assert(lines == 0 and separators == 5 and cfg.position.x == 4);
cfg.arrangement = {{id='unknown'}, {id='local'}, {id='local'}, false};
save();
order('local time date moon clock:jst clock:utc');
cfg.show_vana_date, cfg.show_vana_time, cfg.show_local_time = false, false, false;
cfg.show_moon_percent, cfg.show_custom_clocks = false, false;
save();
frame({});
assert(display.GetSegments(cfg, 12345)[1].value == 'VanaClock (/vc to configure)');
-- Exercise the addon settings callback with two separate character records.
local onSettings, active, saved;
local function copy(t)
    local result = {};
    for k, v in pairs(t) do result[k] = type(v) == 'table' and copy(v) or v; end
    return result;
end
T = function(t) return setmetatable(t, {__index = {copy = copy}}); end
addon = {};
ashita = {events = {register = noop}};
package.loaded.common = {};
package.loaded.chat = {};
package.loaded.settings = {
    load = function(defaults)
        active = copy(defaults);
        active.arrangement, active.colors.rule = nil, nil;
        active.clocks = {{name='Nepal', offset=5.75}};
        return active;
    end,
    register = function(_, _, cb) onSettings = cb; end,
    save = function() saved = copy(active); end,
};
dofile('vanaclock.lua');
assert(#active.arrangement == 9 and active.colors.rule[4] > 0);
active.arrangement = {{id='clock:nepal', rule=true}, {id='local'}};
onSettings(active);
local first = saved;
assert(first.clocks[1].offset == 5.75 and first.arrangement[1].rule);
gui.drag = 'clock:nepal';
active = {position={x=0,y=0}, colors={}, clocks={}};
onSettings(active);
assert(not gui.drag and #saved.arrangement == 8 and not saved.arrangement[1].rule);
active = first;
onSettings(active);
local restored = display.GetSegments(active, 12345);
assert(restored[1].id == 'clock:nepal' and restored[1].rule and restored[2].id == 'local');
print('Arrangement, drag, hidden items, clock changes, dividers and character settings passed.');
