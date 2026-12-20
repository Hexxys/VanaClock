--[[
* vanaclock - Copyright (c) 2026
* Tabbed ImGui configuration window (/vc or /vanaclock), modeled after tCrossBar's /tc UI.
--]]

local imgui    = require('imgui');
local vanatime = require('vanatime');
local arrangement = require('arrangement');
local display = require('display');

local headerColor = { 1.0, 0.75, 0.55, 1.0 };
local mutedColor  = { 0.70, 0.70, 0.70, 1.0 };
local layouts     = { 'vertical', 'horizontal' };

local configgui = {
    is_open       = { false },
    new_name      = { '' },
    new_offset    = { 0.0 },
    format_buf    = nil,
    sep_buf       = nil,
};

local function Help(text)
    if (imgui.ShowHelp ~= nil) then
        imgui.ShowHelp(text, true);
    end
end

local function CheckBox(cfg, saveFn, label, key, helpText)
    local buf = { cfg[key] == true };
    if (imgui.Checkbox(string.format('%s##vc_%s', label, key), buf)) then
        cfg[key] = buf[1];
        saveFn();
    end
    if (helpText ~= nil) then
        Help(helpText);
    end
end

function configgui.ResetDrafts()
    configgui.drag = nil;
    configgui.format_buf = nil;
    configgui.sep_buf = nil;
end

function configgui.Toggle()
    configgui.is_open[1] = not configgui.is_open[1];
    configgui.ResetDrafts();
end

function configgui.Open()
    configgui.is_open[1] = true;
    configgui.ResetDrafts();
end

function configgui.Close()
    configgui.is_open[1] = false;
end

local function Arrange(cfg, save)
    local rows = display.GetSegments(cfg, os.time());
    local count = rows[1].id and #rows or 0;
    local vertical = cfg.layout == 'vertical';
    imgui.TextColored(headerColor, vertical and 'Top to bottom' or 'Left to right');
    imgui.TextColored(mutedColor, 'Drag :: or use Up and Down to move visible items.');
    imgui.TextColored(mutedColor, vertical and 'Rule after draws a horizontal line below an item.'
        or 'Rule after replaces the text separator with a vertical line.');
    imgui.Separator();

    local from, to, toggle;
    if (count == 0) then
        configgui.drag = nil;
        imgui.TextUnformatted('Enable items on the Display tab to arrange them.');
    else
        local height = imgui.GetFrameHeight();
        local width = math.min(510, math.max(410, imgui.GetFontSize() * 29));
        local region = math.min(10, count) * (height + 5) + 4;
        imgui.PushStyleVar(ImGuiStyleVar_ItemSpacing, { 6, 5 });
        if (imgui.BeginChild('##vc_arrange_rows', { width, region }, 0)) then
            local mx, my = imgui.GetMousePos();
            local x, y = imgui.GetCursorScreenPos();
            local top = y + imgui.GetScrollY();
            local right = x + imgui.GetContentRegionAvail();
            local inside = imgui.IsWindowHovered(ImGuiHoveredFlags_AllowWhenBlockedByActiveItem);
            local target, fromAbove;
            local upWidth = imgui.CalcTextSize('Up') + 16;
            local downWidth = imgui.CalcTextSize('Down') + 16;
            local controls = upWidth + downWidth + imgui.CalcTextSize('Rule after') + height + 24;
            for i, row in ipairs(rows) do
                imgui.PushID(row.id);
                local _, ry = imgui.GetCursorScreenPos();
                imgui.Button('::', { height, height });
                if (imgui.IsItemActive() and imgui.IsMouseDragging(0)) then configgui.drag = row.id; end
                if (row.id == configgui.drag) then fromAbove = true; end
                imgui.SameLine();
                imgui.AlignTextToFramePadding();
                local left = imgui.GetCursorScreenPos();
                imgui.PushClipRect({ left, ry }, { right - controls - 4, ry + height }, true);
                imgui.TextUnformatted(row.name);
                imgui.PopClipRect();
                if (imgui.IsItemHovered() and imgui.CalcTextSize(row.name) > right - controls - left - 4) then
                    if (imgui.BeginTooltip()) then
                        imgui.TextUnformatted(row.name);
                        imgui.EndTooltip();
                    end
                end
                imgui.SameLine(right - controls - x, 0);
                if (i > 1) then
                    if (imgui.Button('Up', { upWidth, height })) then from, to = row.id, rows[i - 1].id; end
                else
                    imgui.Dummy({ upWidth, height });
                end
                imgui.SameLine();
                if (i < count) then
                    if (imgui.Button('Down', { downWidth, height })) then from, to = row.id, rows[i + 1].id; end
                else
                    imgui.Dummy({ downWidth, height });
                end
                if (i < count or row.rule) then
                    imgui.SameLine();
                    if (imgui.Checkbox('Rule after', { row.rule })) then toggle = row.id; end
                end
                if (configgui.drag and inside and mx >= x and mx < right and my >= ry and my < ry + height + 5
                    and row.id ~= configgui.drag) then
                    target = row.id;
                    local line = fromAbove and (ry + height) or ry;
                    imgui.GetWindowDrawList():AddLine({ x, line }, { right, line }, imgui.GetColorU32(headerColor), 2);
                end
                imgui.PopID();
            end
            if (configgui.drag and imgui.IsMouseDown(0)) then
                if (my < top + 6) then imgui.SetScrollY(math.max(0, imgui.GetScrollY() - 4)); end
                if (my > top + region - 6) then imgui.SetScrollY(math.min(imgui.GetScrollMaxY(), imgui.GetScrollY() + 4)); end
            elseif (configgui.drag) then
                from, to = configgui.drag, target;
                configgui.drag = nil;
            end
        end
        imgui.EndChild();
        imgui.PopStyleVar();
    end
    -- Commit once after drawing so drag previews never mutate the list.
    if (toggle) then
        for _, row in ipairs(cfg.arrangement) do
            if (row.id == toggle) then row.rule = not row.rule; break; end
        end
        save();
    elseif (from and to and arrangement.Move(cfg, rows, from, to)) then
        save();
    end
    imgui.Separator();
    if (imgui.Button('Reset Order and Rules')) then
        cfg.arrangement = {};
        save();
    end
    Help('Restore the original order and remove all rules. Hidden items keep their places until reset.');
end

function configgui.Render(cfg, callbacks)
    if (not configgui.is_open[1]) then
        return;
    end

    if (configgui.format_buf == nil) then
        configgui.format_buf = { cfg.earth_format or '%I:%M:%S %p' };
    end
    if (configgui.sep_buf == nil) then
        configgui.sep_buf = { cfg.separator or ' | ' };
    end

    local arranging = false;
    local title = string.format('VanaClock v%s Configuration###vanaclock_config', addon and addon.version or '1.0');
    imgui.SetNextWindowSizeConstraints({ 360, -1 }, { 560, 680 });
    if (imgui.Begin(title, configgui.is_open, ImGuiWindowFlags_AlwaysAutoResize)) then
        if (imgui.BeginTabBar('##vc_tabs', ImGuiTabBarFlags_NoCloseWithMiddleMouseButton)) then

            --------------------------------------------------------------------
            -- Tab 1: Display
            --------------------------------------------------------------------
            if (imgui.BeginTabItem('Display##vc_tab_display')) then
                imgui.TextColored(headerColor, 'Layout');
                imgui.SetNextItemWidth(160);
                if (imgui.BeginCombo('Orientation##vc_layout', cfg.layout, ImGuiComboFlags_None)) then
                    for _, mode in ipairs(layouts) do
                        if (imgui.Selectable(mode, cfg.layout == mode)) then
                            cfg.layout = mode;
                            callbacks.save();
                        end
                    end
                    imgui.EndCombo();
                end
                Help('Stack lines vertically or display as a compact single horizontal bar.');

                if (cfg.layout == 'horizontal') then
                    imgui.SetNextItemWidth(120);
                    if (imgui.InputText('Separator##vc_sep', configgui.sep_buf, 32)) then
                        cfg.separator = configgui.sep_buf[1];
                        callbacks.save();
                    end
                    Help('Text placed between items in horizontal layout.');
                end

                CheckBox(cfg, callbacks.save, 'Compact Labels', 'compact_labels', 'Uses short labels like VT, Day, Loc instead of full labels.');

                imgui.Separator();
                imgui.TextColored(headerColor, 'Vana\'diel Time & Moon');
                imgui.BeginGroup();
                CheckBox(cfg, callbacks.save, 'Vana\'diel Time', 'show_vana_time', 'Shows current Vana\'diel clock.');
                CheckBox(cfg, callbacks.save, '24-Hour Vana\'diel', 'vana_24h', 'Formats Vana\'diel time as 00:00-23:59 instead of 12h AM/PM.');
                CheckBox(cfg, callbacks.save, 'Vana\'diel Date', 'show_vana_date', 'Shows YYYY/MM/DD Vana\'diel date.');
                CheckBox(cfg, callbacks.save, 'Combine Date & Time', 'combine_date_time', 'Shows date and time on the same line when both are enabled.');
                CheckBox(cfg, callbacks.save, 'Elemental Day', 'show_vana_day', 'Shows current Vana\'diel weekday (Firesday..Darksday).');
                imgui.EndGroup();
                imgui.SameLine(0, 20);
                imgui.BeginGroup();
                CheckBox(cfg, callbacks.save, 'Color Elemental Day', 'color_elemental_day', 'Color-codes the Vana\'diel day by its element.');
                CheckBox(cfg, callbacks.save, 'Moon Phase Name', 'show_moon_phase', 'Shows the moon phase name (e.g. Waxing Crescent).');
                CheckBox(cfg, callbacks.save, 'Moon Percentage', 'show_moon_percent', 'Shows the moon percentage (0%-100%).');
                CheckBox(cfg, callbacks.save, 'Highlight Full/New', 'highlight_moon_extremes', 'Highlights Full Moon and New Moon in distinct colors.');
                imgui.EndGroup();

                imgui.Separator();
                imgui.TextColored(headerColor, 'Countdowns (Earth Time)');
                CheckBox(cfg, callbacks.save, 'Next Vana\'diel Day', 'show_next_day', 'Shows Earth time remaining until the next elemental day.');
                CheckBox(cfg, callbacks.save, 'Next Full Moon', 'show_next_full_moon', 'Shows Earth time until Full Moon (or time remaining while active).');
                CheckBox(cfg, callbacks.save, 'Next New Moon', 'show_next_new_moon', 'Shows Earth time until New Moon (or time remaining while active).');

                imgui.Separator();
                imgui.TextColored(headerColor, 'Earth Clocks');
                CheckBox(cfg, callbacks.save, 'Local Earth Time', 'show_local_time', 'Shows your system\'s local time.');
                CheckBox(cfg, callbacks.save, 'Custom Timezone Clocks', 'show_custom_clocks', 'Shows custom timezone clocks configured in the Clocks tab.');

                imgui.EndTabItem();
            end

            --------------------------------------------------------------------
            -- Item order and rules
            --------------------------------------------------------------------
            if (imgui.BeginTabItem('Arrange##vc_tab_arrange')) then
                arranging = true;
                Arrange(cfg, callbacks.save);
                imgui.EndTabItem();
            end

            --------------------------------------------------------------------
            -- Tab 2: Appearance
            --------------------------------------------------------------------
            if (imgui.BeginTabItem('Appearance##vc_tab_appearance')) then
                imgui.TextColored(headerColor, 'Size & Style');

                local scaleBuf = { cfg.font_scale };
                imgui.SetNextItemWidth(180);
                if (imgui.SliderFloat('Font Scale##vc_scale', scaleBuf, 0.70, 2.50, '%.2f', ImGuiSliderFlags_AlwaysClamp)) then
                    cfg.font_scale = scaleBuf[1];
                    callbacks.save();
                end

                local alphaBuf = { cfg.bg_alpha };
                imgui.SetNextItemWidth(180);
                if (imgui.SliderFloat('Background Opacity##vc_alpha', alphaBuf, 0.00, 1.00, '%.2f', ImGuiSliderFlags_AlwaysClamp)) then
                    cfg.bg_alpha = alphaBuf[1];
                    callbacks.save();
                end

                local padX = { cfg.padding_x };
                imgui.SetNextItemWidth(180);
                if (imgui.SliderFloat('Padding X##vc_padx', padX, 0.0, 24.0, '%.0f', ImGuiSliderFlags_AlwaysClamp)) then
                    cfg.padding_x = math.floor(padX[1] + 0.5);
                    callbacks.save();
                end

                local padY = { cfg.padding_y };
                imgui.SetNextItemWidth(180);
                if (imgui.SliderFloat('Padding Y##vc_pady', padY, 0.0, 24.0, '%.0f', ImGuiSliderFlags_AlwaysClamp)) then
                    cfg.padding_y = math.floor(padY[1] + 0.5);
                    callbacks.save();
                end

                local roundBuf = { cfg.rounding };
                imgui.SetNextItemWidth(180);
                if (imgui.SliderFloat('Corner Rounding##vc_round', roundBuf, 0.0, 16.0, '%.0f', ImGuiSliderFlags_AlwaysClamp)) then
                    cfg.rounding = math.floor(roundBuf[1] + 0.5);
                    callbacks.save();
                end

                CheckBox(cfg, callbacks.save, 'Show Window Border', 'show_border');

                imgui.Separator();
                imgui.TextColored(headerColor, 'Colors');
                local colFlags = ImGuiColorEditFlags_NoInputs;
                if (imgui.ColorEdit4('Value Text##vc_col_text', cfg.colors.text, colFlags)) then
                    callbacks.save();
                end
                imgui.SameLine(0, 20);
                if (imgui.ColorEdit4('Labels##vc_col_label', cfg.colors.label, colFlags)) then
                    callbacks.save();
                end
                if (imgui.ColorEdit4('Background##vc_col_bg', cfg.colors.background, colFlags)) then
                    callbacks.save();
                end
                imgui.SameLine(0, 20);
                if (imgui.ColorEdit4('Border##vc_col_border', cfg.colors.border, colFlags)) then
                    callbacks.save();
                end

                if (imgui.ColorEdit4('Rules##vc_col_rules', cfg.colors.rule, colFlags)) then
                    callbacks.save();
                end

                imgui.Separator();
                imgui.TextColored(headerColor, 'Position');
                imgui.TextColored(mutedColor, 'Tip: Unlock and left-click drag the clock directly on screen.');

                local posX = { cfg.position.x };
                imgui.SetNextItemWidth(120);
                if (imgui.InputInt('X##vc_pos_x', posX, 5, 25)) then
                    cfg.position.x = posX[1];
                    callbacks.apply_pos();
                    callbacks.save();
                end
                imgui.SameLine(0, 15);
                local posY = { cfg.position.y };
                imgui.SetNextItemWidth(120);
                if (imgui.InputInt('Y##vc_pos_y', posY, 5, 25)) then
                    cfg.position.y = posY[1];
                    callbacks.apply_pos();
                    callbacks.save();
                end

                if (imgui.Button('Reset Position##vc_reset_pos')) then
                    callbacks.reset_pos();
                end

                imgui.EndTabItem();
            end

            --------------------------------------------------------------------
            -- Tab 3: Clocks
            --------------------------------------------------------------------
            if (imgui.BeginTabItem('Clocks##vc_tab_clocks')) then
                imgui.TextColored(headerColor, 'Earth Time Format');
                imgui.SetNextItemWidth(200);
                if (imgui.InputText('Format##vc_earth_fmt', configgui.format_buf, 64)) then
                    cfg.earth_format = configgui.format_buf[1];
                    callbacks.save();
                end
                Help('Standard strftime format (e.g. %I:%M:%S %p for 12h, %H:%M:%S for 24h).');

                if (imgui.Button('12h##vc_fmt_12')) then
                    cfg.earth_format = '%I:%M:%S %p';
                    configgui.format_buf[1] = cfg.earth_format;
                    callbacks.save();
                end
                imgui.SameLine();
                if (imgui.Button('24h##vc_fmt_24')) then
                    cfg.earth_format = '%H:%M:%S';
                    configgui.format_buf[1] = cfg.earth_format;
                    callbacks.save();
                end
                imgui.SameLine();
                if (imgui.Button('24h Short##vc_fmt_24s')) then
                    cfg.earth_format = '%H:%M';
                    configgui.format_buf[1] = cfg.earth_format;
                    callbacks.save();
                end

                imgui.TextColored(mutedColor, 'Preview: ' .. vanatime.FormatEarthClock(cfg.earth_format, nil));

                imgui.Separator();
                imgui.TextColored(headerColor, 'Add / Update Timezone Clock');
                imgui.SetNextItemWidth(140);
                imgui.InputText('Name##vc_new_name', configgui.new_name, 32);
                Help('Short label such as JST, UTC, EST, PST.');

                imgui.SetNextItemWidth(140);
                imgui.InputFloat('UTC Offset (hrs)##vc_new_off', configgui.new_offset, 0.25, 1.0, '%.2f');
                Help('Hours relative to UTC (e.g. JST = +9, EST = -5, PST = -8).');

                if (imgui.Button('Add / Update Clock##vc_add_clock')) then
                    local name = (configgui.new_name[1] or ''):gsub('^%s+', ''):gsub('%s+$', '');
                    if (#name > 0) then
                        callbacks.add_clock(name, configgui.new_offset[1]);
                        configgui.new_name[1] = '';
                    end
                end

                imgui.Separator();
                imgui.TextColored(headerColor, 'Configured Clocks');
                if (#cfg.clocks == 0) then
                    imgui.TextColored(mutedColor, 'No custom timezone clocks added.');
                else
                    local toRemove = nil;
                    for idx, entry in ipairs(cfg.clocks) do
                        local preview = vanatime.FormatEarthClock(cfg.earth_format, tonumber(entry.offset) or 0);
                        imgui.Text(string.format('%s (UTC%+.2f): %s', entry.name, tonumber(entry.offset) or 0, preview));
                        imgui.SameLine(0, 12);
                        if (imgui.Button(string.format('Remove##vc_rem_%d', idx))) then
                            toRemove = idx;
                        end
                    end
                    if (toRemove ~= nil) then
                        table.remove(cfg.clocks, toRemove);
                        callbacks.save();
                    end
                end

                imgui.EndTabItem();
            end

            --------------------------------------------------------------------
            -- Tab 4: Behavior
            --------------------------------------------------------------------
            if (imgui.BeginTabItem('Behavior##vc_tab_behavior')) then
                imgui.TextColored(headerColor, 'Widget Behavior');
                CheckBox(cfg, callbacks.save, 'Visible', 'visible', 'Master visibility toggle for the clock widget.');
                CheckBox(cfg, callbacks.save, 'Lock Position', 'locked', 'Prevents accidentally dragging the clock.');
                CheckBox(cfg, callbacks.save, 'Click-Through When Locked', 'click_through_when_locked', 'Passes all mouse clicks through the clock while locked (disables right-click menu while locked).');

                imgui.Separator();
                imgui.TextColored(headerColor, 'Hide UI');
                CheckBox(cfg, callbacks.save, 'While Zoning', 'hide_while_zoning', 'Hides the clock while zoning or on the title screen.');
                CheckBox(cfg, callbacks.save, 'During Cutscenes', 'hide_while_cutscene', 'Hides the clock while an in-game cutscene/event is active.');
                CheckBox(cfg, callbacks.save, 'While Map Open', 'hide_while_map', 'Hides the clock while the map or region menu is open.');
                CheckBox(cfg, callbacks.save, 'While Chat Expanded', 'hide_while_chat', 'Hides the clock while the chat log is expanded.');

                imgui.Separator();
                imgui.TextColored(headerColor, 'Settings Management');
                if (imgui.Button('Save##vc_save')) then
                    callbacks.save();
                end
                imgui.SameLine();
                if (imgui.Button('Reload##vc_reload')) then
                    callbacks.reload();
                    configgui.format_buf = nil;
                    configgui.sep_buf = nil;
                end
                imgui.SameLine();
                if (imgui.Button('Reset All Defaults##vc_reset_all')) then
                    callbacks.reset_all();
                    configgui.format_buf = nil;
                    configgui.sep_buf = nil;
                end

                imgui.EndTabItem();
            end

            imgui.EndTabBar();
        end
    end
    imgui.End();
    if (not arranging or not imgui.IsMouseDown(0)) then configgui.drag = nil; end
end

return configgui;
