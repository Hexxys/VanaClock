--[[
* vanaclock - Copyright (c) 2026
* Frameless draggable ImGui HUD widget with persistent per-character positioning.
--]]

local bit      = require('bit');
local imgui    = require('imgui');
local vanatime = require('vanatime');
local arrangement = require('arrangement');

local display = {
    is_open           = { true },
    pending_pos_apply = true,
    pos_dirty         = false,
    manual_hide       = false,
    ptrs              = {
        game_menu        = 0,
        event_system     = 0,
        interface_hidden = 0,
        chat_expanded    = 0,
    },
};

local alt_maps = {
    ['menu    cnqframe'] = true,
    ['menu    scanlist'] = true,
};

function display.InitPointers()
    if (ashita == nil or ashita.memory == nil or type(ashita.memory.find) ~= 'function') then
        return;
    end
    display.ptrs.game_menu        = ashita.memory.find('FFXiMain.dll', 0, '8B480C85C974??8B510885D274??3B05', 16, 0) or 0;
    display.ptrs.event_system     = ashita.memory.find('FFXiMain.dll', 0, 'A0????????84C0741AA1????????85C0741166A1????????663B05????????0F94C0C3', 0, 0) or 0;
    display.ptrs.interface_hidden = ashita.memory.find('FFXiMain.dll', 0, '8B4424046A016A0050B9????????E8????????F6D81BC040C3', 0, 0) or 0;
    display.ptrs.chat_expanded    = ashita.memory.find('FFXiMain.dll', 0, '83EC??B9????????E8????????0FBF4C24??84C0', 0x04, 0) or 0;
end

local function GetMenuName()
    if (display.ptrs.game_menu == 0) then
        return '';
    end
    local subPointer = ashita.memory.read_uint32(display.ptrs.game_menu);
    if (subPointer == 0) then
        return '';
    end
    local subValue = ashita.memory.read_uint32(subPointer);
    if (subValue == 0) then
        return '';
    end
    local menuHeader = ashita.memory.read_uint32(subValue + 4);
    if (menuHeader == 0) then
        return '';
    end
    local menuName = ashita.memory.read_string(menuHeader + 0x46, 16) or '';
    return string.gsub(menuName, '\x00', '');
end

local function GetChatExpanded()
    if (display.ptrs.chat_expanded == 0) then
        return false;
    end
    local ptr = ashita.memory.read_uint32(display.ptrs.chat_expanded);
    if (ptr == 0) then
        return false;
    end
    return (ashita.memory.read_uint8(ptr + 0xF1) ~= 0);
end

local function GetEventSystemActive()
    if (display.ptrs.event_system == 0) then
        return false;
    end
    local ptr = ashita.memory.read_uint32(display.ptrs.event_system + 1);
    if (ptr == 0) then
        return false;
    end
    return (ashita.memory.read_uint8(ptr) == 1);
end

local function GetInterfaceHidden()
    if (display.ptrs.interface_hidden == 0) then
        return false;
    end
    local ptr = ashita.memory.read_uint32(display.ptrs.interface_hidden + 10);
    if (ptr == 0) then
        return false;
    end
    return (ashita.memory.read_uint8(ptr + 0xB4) == 1);
end

local function IsLoggedIn()
    if (AshitaCore == nil) then
        return true;
    end
    local mem = AshitaCore:GetMemoryManager();
    if (mem == nil) then
        return true;
    end
    local player = mem:GetPlayer();
    if (player ~= nil and player:GetLoginStatus() ~= 2) then
        return false;
    end
    local party = mem:GetParty();
    local entity = mem:GetEntity();
    if (party ~= nil and entity ~= nil) then
        local idx = party:GetMemberTargetIndex(0);
        if (idx == 0) then
            return false;
        end
        local flags = entity:GetRenderFlags0(idx);
        if (bit.band(flags, 0x200) == 0) or (bit.band(flags, 0x4000) ~= 0) then
            return false;
        end
    end
    return true;
end

function display.ShouldHide(cfg)
    if (display.manual_hide or not cfg.visible) then
        return true;
    end
    if (cfg.hide_while_zoning and not IsLoggedIn()) then
        return true;
    end
    if (cfg.hide_while_cutscene and GetEventSystemActive()) then
        return true;
    end
    if (cfg.hide_while_map) then
        local activeMenu = GetMenuName();
        if (string.sub(activeMenu, 1, 11) == 'menu    map') or (alt_maps[activeMenu]) then
            return true;
        end
    end
    if (cfg.hide_while_chat and GetChatExpanded()) then
        return true;
    end
    if (GetInterfaceHidden()) then
        return true;
    end
    return false;
end

-- Font scaling compatibility for Ashita 4.30 (ImGui 1.92 PushFont) and 4.16+ (SetWindowFontScale).
local function ApplyFontScale(scale)
    if (scale == nil or math.abs(scale - 1.0) < 0.001) then
        return false;
    end
    if (imgui.SetWindowFontScale ~= nil) then
        imgui.SetWindowFontScale(scale);
        return false;
    end
    if (imgui.PushFont ~= nil and imgui.GetFont ~= nil and imgui.GetFontSize ~= nil) then
        imgui.PushFont(imgui.GetFont(), imgui.GetFontSize() * scale);
        return true;
    end
    return false;
end

local function UnapplyFontScale(pushed)
    if (pushed and imgui.PopFont ~= nil) then
        imgui.PopFont();
    end
end

-- Builds the ordered list of display segments from current snapshot + settings.
-- Stable IDs and full names let Arrange reuse the cached visible segments.
function display.BuildSegments(cfg, snap, now)
    local byId = {};
    local compact = (cfg.compact_labels == true);

    local function add(id, labelFull, labelCompact, value, valueColor, name)
        local lbl = compact and labelCompact or labelFull;
        byId[id] = {
            id = id,
            name = name or labelFull:gsub(':$', ''),
            label = lbl,
            value = value,
            value_color = valueColor,
        };
    end

    if (cfg.show_vana_time) then
        local timeStr = vanatime.FormatVanaTime(snap.hour, snap.minute, cfg.vana_24h);
        if (cfg.show_vana_date and cfg.combine_date_time) then
            timeStr = string.format('%s %s', snap.date_str, timeStr);
        end
        add('time', 'Vana\'diel:', 'VT', timeStr, nil,
            cfg.show_vana_date and cfg.combine_date_time and 'Date and Time' or 'Vana\'diel Time');
    end

    if (cfg.show_vana_date and not (cfg.show_vana_time and cfg.combine_date_time)) then
        add('date', 'Date:', 'Date', snap.date_str, nil);
    end

    if (cfg.show_vana_day) then
        local dayText = compact and snap.weekday_short or snap.weekday;
        local dayColor = cfg.color_elemental_day and snap.weekday_color or nil;
        add('day', 'Day:', 'Day', dayText, dayColor);
    end

    if (cfg.show_moon_phase or cfg.show_moon_percent) then
        local moonText = '';
        if (cfg.show_moon_phase and cfg.show_moon_percent) then
            moonText = string.format('%s (%d%%)', snap.moon_phase, snap.moon_percent);
        elseif (cfg.show_moon_phase) then
            moonText = snap.moon_phase;
        else
            moonText = string.format('%d%%', snap.moon_percent);
        end
        local moonColor = nil;
        if (cfg.highlight_moon_extremes) then
            if (snap.full_moon_active) then
                moonColor = { 1.00, 0.95, 0.55, 1.00 };
            elseif (snap.new_moon_active) then
                moonColor = { 0.68, 0.72, 0.90, 1.00 };
            end
        end
        add('moon', 'Moon:', 'Moon', moonText, moonColor);
    end

    if (cfg.show_next_day) then
        local nextText = string.format('%s in %s',
            compact and snap.next_weekday:sub(1, 5) or snap.next_weekday,
            vanatime.FormatDuration(snap.sec_to_next_day));
        if (compact) then
            local nextInfo = vanatime.Weekdays[(snap.weekday_index + 1) % 8];
            nextText = string.format('%s %s', nextInfo and nextInfo.Short or '', vanatime.FormatDuration(snap.sec_to_next_day));
        end
        local nextColor = cfg.color_elemental_day and snap.next_weekday_color or nil;
        add('next_day', 'Next Day:', 'Next', nextText, nextColor);
    end

    if (cfg.show_next_full_moon) then
        local fmText;
        local fmColor = nil;
        if (snap.full_moon_active) then
            fmText = string.format('Active (%s left)', vanatime.FormatDuration(snap.full_moon_remaining));
            fmColor = { 1.00, 0.95, 0.55, 1.00 };
        else
            fmText = vanatime.FormatDuration(snap.sec_to_full_moon);
        end
        add('full', 'Full Moon:', 'FM', fmText, fmColor);
    end

    if (cfg.show_next_new_moon) then
        local nmText;
        local nmColor = nil;
        if (snap.new_moon_active) then
            nmText = string.format('Active (%s left)', vanatime.FormatDuration(snap.new_moon_remaining));
            nmColor = { 0.68, 0.72, 0.90, 1.00 };
        else
            nmText = vanatime.FormatDuration(snap.sec_to_new_moon);
        end
        add('new', 'New Moon:', 'NM', nmText, nmColor);
    end

    if (cfg.show_local_time) then
        local localStr = vanatime.FormatEarthClock(cfg.earth_format, nil, now);
        add('local', 'Local:', 'Loc', localStr, nil, 'Local Earth Time');
    end

    if (cfg.show_custom_clocks and type(cfg.clocks) == 'table') then
        for _, entry in ipairs(cfg.clocks) do
            if (type(entry) == 'table' and type(entry.name) == 'string' and entry.offset ~= nil) then
                local cStr = vanatime.FormatEarthClock(cfg.earth_format, tonumber(entry.offset) or 0, now);
                add(arrangement.ClockId(entry.name), entry.name .. ':', entry.name, cStr, nil);
            end
        end
    end

    local segments = {};
    for _, row in ipairs(arrangement.Order(cfg)) do
        local segment = byId[row.id];
        if (segment) then
            segment.rule = row.rule;
            segments[#segments + 1] = segment;
        end
    end
    return segments;
end

function display.RequestPositionApply()
    display.pending_pos_apply = true;
end

function display.FlushPosition(saveFn)
    if (display.pos_dirty and type(saveFn) == 'function') then
        display.pos_dirty = false;
        saveFn();
    end
end

local cachedSecond, cachedSegments, cachedConfig;

function display.Invalidate()
    cachedSecond = nil;
end

function display.GetSegments(cfg, now)
    if (cachedSecond == now and cachedConfig == cfg) then
        return cachedSegments;
    end
    local segments = display.BuildSegments(cfg, vanatime.GetSnapshot(now), now);
    if (#segments == 0) then
        -- Always render a tiny hint if user disabled every display item so it never mysteriously vanishes.
        table.insert(segments, {
            label = nil,
            value = 'VanaClock (/vc to configure)',
            value_color = { 0.85, 0.85, 0.85, 1.0 },
        });
    end

    cachedSecond, cachedSegments, cachedConfig = now, segments, cfg;
    return segments;
end

function display.Render(cfg, saveFn, openConfigFn, resetPosFn)
    if (display.ShouldHide(cfg)) then
        return;
    end

    local segments = display.GetSegments(cfg, os.time());

    -- Apply saved position when requested (load, reset, char switch, /vc pos).
    if (display.pending_pos_apply) then
        imgui.SetNextWindowPos({ cfg.position.x, cfg.position.y }, ImGuiCond_Always);
        display.pending_pos_apply = false;
    else
        imgui.SetNextWindowPos({ cfg.position.x, cfg.position.y }, ImGuiCond_FirstUseEver);
    end

    local flags = bit.bor(
        ImGuiWindowFlags_NoDecoration,
        ImGuiWindowFlags_AlwaysAutoResize,
        ImGuiWindowFlags_NoSavedSettings,
        ImGuiWindowFlags_NoFocusOnAppearing,
        ImGuiWindowFlags_NoNav
    );

    if (cfg.locked) then
        flags = bit.bor(flags, ImGuiWindowFlags_NoMove);
        if (cfg.click_through_when_locked) then
            flags = bit.bor(flags, ImGuiWindowFlags_NoInputs);
        end
    end

    local bg = cfg.colors.background;
    local borderCol = cfg.colors.border;
    local labelCol = cfg.colors.label;
    local textCol = cfg.colors.text;

    imgui.SetNextWindowBgAlpha(cfg.bg_alpha);
    imgui.PushStyleColor(ImGuiCol_WindowBg, { bg[1], bg[2], bg[3], cfg.bg_alpha });
    imgui.PushStyleColor(ImGuiCol_Border, borderCol);
    imgui.PushStyleVar(ImGuiStyleVar_WindowPadding, { cfg.padding_x, cfg.padding_y });
    imgui.PushStyleVar(ImGuiStyleVar_WindowRounding, cfg.rounding);
    imgui.PushStyleVar(ImGuiStyleVar_WindowBorderSize, cfg.show_border and 1.0 or 0.0);

    display.is_open[1] = true;
    if (imgui.Begin('VanaClock##vanaclock_hud', display.is_open, flags)) then
        local fontPushed = ApplyFontScale(cfg.font_scale);

        local horizontal = (cfg.layout == 'horizontal');
        local sep = cfg.separator or ' | ';

        for idx, seg in ipairs(segments) do
            if (idx > 1 and segments[idx - 1].rule) then
                if (horizontal) then
                    local height = imgui.GetTextLineHeight();
                    local gap = math.max(5, math.floor(height * 0.45));
                    imgui.SameLine(0, gap);
                    local x, y = imgui.GetCursorScreenPos();
                    imgui.Dummy({ 1, height });
                    imgui.GetWindowDrawList():AddLine({ x, y }, { x, y + height }, imgui.GetColorU32(cfg.colors.rule), 1);
                    imgui.SameLine(0, gap);
                else
                    imgui.PushStyleColor(ImGuiCol_Separator, cfg.colors.rule);
                    imgui.Separator();
                    imgui.PopStyleColor();
                end
            elseif (horizontal and idx > 1) then
                imgui.SameLine(0, 0);
                imgui.TextColored(labelCol, sep);
                imgui.SameLine(0, 0);
            end

            if (seg.label ~= nil and seg.label ~= '') then
                imgui.TextColored(labelCol, seg.label);
                imgui.SameLine(0, 5);
            end
            imgui.TextColored(seg.value_color or textCol, seg.value);
        end

        -- Sync window position back to settings whenever dragged.
        if (not cfg.locked) then
            local wx, wy = imgui.GetWindowPos();
            if (wx ~= nil and wy ~= nil) then
                local rx = math.floor(wx + 0.5);
                local ry = math.floor(wy + 0.5);
                if (rx ~= cfg.position.x or ry ~= cfg.position.y) then
                    cfg.position.x = rx;
                    cfg.position.y = ry;
                    display.pos_dirty = true;
                end
            end
            if (display.pos_dirty and not imgui.IsMouseDragging(0)) then
                display.FlushPosition(saveFn);
            end
        end

        UnapplyFontScale(fontPushed);

        -- Right-click context menu (when not click-through).
        if (not (cfg.locked and cfg.click_through_when_locked)) then
            if (imgui.BeginPopupContextWindow('##vanaclock_ctx')) then
                if (imgui.MenuItem(cfg.locked and 'Unlock Position' or 'Lock Position')) then
                    cfg.locked = not cfg.locked;
                    saveFn();
                end
                if (imgui.MenuItem(horizontal and 'Switch to Vertical Layout' or 'Switch to Horizontal Layout')) then
                    cfg.layout = horizontal and 'vertical' or 'horizontal';
                    saveFn();
                end
                imgui.Separator();
                if (imgui.MenuItem('Settings (/vc)')) then
                    openConfigFn();
                end
                if (imgui.MenuItem('Reset Position')) then
                    resetPosFn();
                end
                if (imgui.MenuItem('Hide Clock')) then
                    display.manual_hide = true;
                end
                imgui.EndPopup();
            end
        end
    end
    imgui.End();

    imgui.PopStyleVar(3);
    imgui.PopStyleColor(2);
end

return display;
