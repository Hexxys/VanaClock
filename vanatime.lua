--[[
* vanaclock - Copyright (c) 2026
* Vana'diel & Earth time engine using Ashita v4's native ffxi.time library
* with automatic fallback to memory scan / Earth epoch calculation.
--]]

local vanatime = {};

-- Elemental weekday table (0 = Firesday .. 7 = Darksday) with RGBA ImGui colors.
vanatime.Weekdays = {
    [0] = { Name = 'Firesday',      Short = 'Fire',  Color = { 1.00, 0.38, 0.32, 1.00 } },
    [1] = { Name = 'Earthsday',     Short = 'Earth', Color = { 0.90, 0.72, 0.30, 1.00 } },
    [2] = { Name = 'Watersday',     Short = 'Water', Color = { 0.35, 0.68, 1.00, 1.00 } },
    [3] = { Name = 'Windsday',      Short = 'Wind',  Color = { 0.38, 0.92, 0.45, 1.00 } },
    [4] = { Name = 'Iceday',        Short = 'Ice',   Color = { 0.55, 0.92, 1.00, 1.00 } },
    [5] = { Name = 'Lightningsday', Short = 'Ltng',  Color = { 0.80, 0.48, 1.00, 1.00 } },
    [6] = { Name = 'Lightsday',     Short = 'Light', Color = { 1.00, 1.00, 0.85, 1.00 } },
    [7] = { Name = 'Darksday',      Short = 'Dark',  Color = { 0.72, 0.68, 0.80, 1.00 } },
};

-- Canonical 84-day Vana'diel lunar cycle (1 = 100% Full Moon peak, 43 = 0% New Moon trough).
vanatime.MoonPhasePercent = {
    100, 98, 95, 93, 90, 88, 86, 83, 81, 79, 76, 74, 71, 69,
     67, 64, 62, 60, 57, 55, 52, 50, 48, 45, 43, 40, 38, 36,
     33, 31, 29, 26, 24, 21, 19, 17, 14, 12, 10,  7,  5,  2,
      0,  2,  5,  7, 10, 12, 14, 17, 19, 21, 24, 26, 29, 31,
     33, 36, 38, 40, 43, 45, 48, 50, 52, 55, 57, 60, 62, 64,
     67, 69, 71, 74, 76, 79, 81, 83, 86, 88, 90, 93, 95, 98,
};

vanatime.MoonPhaseName = {
    -- 1..3: Full Moon
    'Full Moon', 'Full Moon', 'Full Moon',
    -- 4..17: Waning Gibbous
    'Waning Gibbous', 'Waning Gibbous', 'Waning Gibbous', 'Waning Gibbous',
    'Waning Gibbous', 'Waning Gibbous', 'Waning Gibbous', 'Waning Gibbous',
    'Waning Gibbous', 'Waning Gibbous', 'Waning Gibbous', 'Waning Gibbous',
    'Waning Gibbous', 'Waning Gibbous',
    -- 18..25: Last Quarter
    'Last Quarter', 'Last Quarter', 'Last Quarter', 'Last Quarter',
    'Last Quarter', 'Last Quarter', 'Last Quarter', 'Last Quarter',
    -- 26..38: Waning Crescent
    'Waning Crescent', 'Waning Crescent', 'Waning Crescent', 'Waning Crescent',
    'Waning Crescent', 'Waning Crescent', 'Waning Crescent', 'Waning Crescent',
    'Waning Crescent', 'Waning Crescent', 'Waning Crescent', 'Waning Crescent',
    'Waning Crescent',
    -- 39..45: New Moon
    'New Moon', 'New Moon', 'New Moon', 'New Moon',
    'New Moon', 'New Moon', 'New Moon',
    -- 46..58: Waxing Crescent
    'Waxing Crescent', 'Waxing Crescent', 'Waxing Crescent', 'Waxing Crescent',
    'Waxing Crescent', 'Waxing Crescent', 'Waxing Crescent', 'Waxing Crescent',
    'Waxing Crescent', 'Waxing Crescent', 'Waxing Crescent', 'Waxing Crescent',
    'Waxing Crescent',
    -- 59..66: First Quarter
    'First Quarter', 'First Quarter', 'First Quarter', 'First Quarter',
    'First Quarter', 'First Quarter', 'First Quarter', 'First Quarter',
    -- 67..80: Waxing Gibbous
    'Waxing Gibbous', 'Waxing Gibbous', 'Waxing Gibbous', 'Waxing Gibbous',
    'Waxing Gibbous', 'Waxing Gibbous', 'Waxing Gibbous', 'Waxing Gibbous',
    'Waxing Gibbous', 'Waxing Gibbous', 'Waxing Gibbous', 'Waxing Gibbous',
    'Waxing Gibbous', 'Waxing Gibbous',
    -- 81..84: Full Moon
    'Full Moon', 'Full Moon', 'Full Moon', 'Full Moon',
};

local SECONDS_PER_VANA_DAY = 3456; -- 24 Vana'diel hours * 144 Earth seconds/hr = 57m 36s
local VANA_EPOCH_UNIX = 1009810800; -- 2002-01-01 00:00:00 JST (Vana'diel 0886/01/01 00:00 Firesday)

-- Load native Ashita v4 ffxi.time library if available.
local ffxi_time = nil;
local fallback_ptr = 0;

function vanatime.Init()
    local ok, lib = pcall(require, 'ffxi.time');
    if (ok and type(lib) == 'table' and type(lib.get_game_time_raw) == 'function') then
        ffxi_time = lib;
        return 'ffxi.time';
    end

    if (ashita ~= nil and ashita.memory ~= nil and type(ashita.memory.find) == 'function') then
        fallback_ptr = ashita.memory.find('FFXiMain.dll', 0, 'B0015EC390518B4C24088D4424005068', 0x34, 0) or 0;
        if (fallback_ptr ~= 0) then
            return 'memory';
        end
    end

    return 'earth_fallback';
end

function vanatime.GetUtcDiff()
    local now = os.time();
    return os.difftime(now, os.time(os.date('!*t', now)));
end

function vanatime.FormatDuration(totalSeconds)
    local secs = math.max(0, math.floor(tonumber(totalSeconds) or 0));
    local days = math.floor(secs / 86400);
    local hours = math.floor((secs % 86400) / 3600);
    local mins = math.floor((secs % 3600) / 60);
    local remSecs = secs % 60;

    if (days > 0) then
        return string.format('%dd %02dh %02dm', days, hours, mins);
    elseif (hours > 0) then
        return string.format('%dh %02dm %02ds', hours, mins, remSecs);
    else
        return string.format('%dm %02ds', mins, remSecs);
    end
end

function vanatime.FormatVanaTime(hour, minute, use24h)
    if (use24h ~= false) then
        return string.format('%02d:%02d', hour, minute);
    end
    local suffix = (hour >= 12) and 'PM' or 'AM';
    local h12 = hour % 12;
    if (h12 == 0) then
        h12 = 12;
    end
    return string.format('%d:%02d %s', h12, minute, suffix);
end

-- Computes Vana'diel date/time/moon/countdown snapshot from Earth seconds since Vana'diel 0886/01/01 00:00.
function vanatime.ComputeFromEpochSeconds(rawSeconds, overrideFields)
    local raw = math.max(0, math.floor(tonumber(rawSeconds) or 0));
    local daysSince886 = math.floor(raw / SECONDS_PER_VANA_DAY);
    local secIntoDay = raw % SECONDS_PER_VANA_DAY;

    local year = (overrideFields and overrideFields.year) or (886 + math.floor(daysSince886 / 360));
    local month = (overrideFields and overrideFields.month) or (math.floor((daysSince886 % 360) / 30) + 1);
    local day = (overrideFields and overrideFields.day) or ((daysSince886 % 30) + 1);
    local weekdayIdx = (overrideFields and overrideFields.weekday) or (daysSince886 % 8);
    local hour = (overrideFields and overrideFields.hour) or (math.floor(secIntoDay / 144) % 24);
    local minute = (overrideFields and overrideFields.minute) or (math.floor((secIntoDay % 144) / 2.4) % 60);

    -- Total days since Vana'diel year 0 (at 886/01/01, totalDays = 318960, (318960+26)%84 + 1 = 39).
    local totalDays = (year * 360) + ((month - 1) * 30) + (day - 1);
    local moonIndex = ((totalDays + 26) % 84) + 1;
    local moonName = vanatime.MoonPhaseName[moonIndex] or 'Unknown';
    local moonPercent = (overrideFields and overrideFields.moonPercent) or vanatime.MoonPhasePercent[moonIndex] or 0;
    local isWaxing = (moonIndex >= 43 and moonIndex <= 84);

    -- Earth seconds remaining in current Vana'diel day.
    local secToNextDay = SECONDS_PER_VANA_DAY - secIntoDay;

    -- Full Moon spans moonIndex 81..84 and 1..3.
    local fullMoonActive = (moonIndex >= 81) or (moonIndex <= 3);
    local secToFullMoon = 0;
    local fullMoonRemaining = 0;
    if (fullMoonActive) then
        local daysRemaining = (3 - moonIndex) % 84;
        fullMoonRemaining = (daysRemaining * SECONDS_PER_VANA_DAY) + secToNextDay;
    else
        local daysUntil = (81 - moonIndex - 1);
        secToFullMoon = (daysUntil * SECONDS_PER_VANA_DAY) + secToNextDay;
    end

    -- New Moon spans moonIndex 39..45.
    local newMoonActive = (moonIndex >= 39) and (moonIndex <= 45);
    local secToNewMoon = 0;
    local newMoonRemaining = 0;
    if (newMoonActive) then
        local daysRemaining = 45 - moonIndex;
        newMoonRemaining = (daysRemaining * SECONDS_PER_VANA_DAY) + secToNextDay;
    else
        local daysUntil = (39 - moonIndex - 1) % 84;
        secToNewMoon = (daysUntil * SECONDS_PER_VANA_DAY) + secToNextDay;
    end

    local weekdayInfo = vanatime.Weekdays[weekdayIdx] or vanatime.Weekdays[0];
    local nextWeekdayInfo = vanatime.Weekdays[(weekdayIdx + 1) % 8] or vanatime.Weekdays[0];

    return {
        raw = raw,
        year = year,
        month = month,
        day = day,
        date_str = string.format('%04d/%02d/%02d', year, month, day),
        hour = hour,
        minute = minute,
        weekday_index = weekdayIdx,
        weekday = weekdayInfo.Name,
        weekday_short = weekdayInfo.Short,
        weekday_color = weekdayInfo.Color,
        next_weekday = nextWeekdayInfo.Name,
        next_weekday_color = nextWeekdayInfo.Color,
        moon_index = moonIndex,
        moon_phase = moonName,
        moon_percent = moonPercent,
        moon_waxing = isWaxing,
        sec_to_next_day = secToNextDay,
        full_moon_active = fullMoonActive,
        sec_to_full_moon = secToFullMoon,
        full_moon_remaining = fullMoonRemaining,
        new_moon_active = newMoonActive,
        sec_to_new_moon = secToNewMoon,
        new_moon_remaining = newMoonRemaining,
    };
end

function vanatime.GetSnapshot()
    if (ffxi_time ~= nil) then
        local raw = ffxi_time.get_game_time_raw();
        if (raw ~= nil and raw > 0) then
            return vanatime.ComputeFromEpochSeconds(raw, {
                year = ffxi_time.get_game_year(raw),
                month = ffxi_time.get_game_month(raw),
                day = ffxi_time.get_game_day(raw),
                weekday = ffxi_time.get_game_weekday(raw),
                hour = ffxi_time.get_game_hours(raw),
                minute = ffxi_time.get_game_minutes(raw),
                moonPercent = ffxi_time.get_game_moon_percent(raw),
            });
        end
    end

    if (fallback_ptr ~= 0 and ashita ~= nil and ashita.memory ~= nil) then
        local ptr = ashita.memory.read_uint32(fallback_ptr);
        if (ptr ~= nil and ptr ~= 0) then
            local rawTs = ashita.memory.read_uint32(ptr + 0x0C);
            if (rawTs ~= nil and rawTs > 0) then
                -- rawTs + 92514960 is Earth seconds since year 0; subtract 886*360*3456 to align with 886 epoch.
                local rawSince886 = (rawTs + 92514960) - (886 * 360 * SECONDS_PER_VANA_DAY);
                return vanatime.ComputeFromEpochSeconds(rawSince886);
            end
        end
    end

    -- Pure Earth-clock fallback (e.g., title screen before game time initializes or standalone tests).
    local rawSince886 = os.time() - VANA_EPOCH_UNIX;
    return vanatime.ComputeFromEpochSeconds(rawSince886);
end

function vanatime.FormatEarthClock(formatStr, utcOffsetHours, utcDiff)
    local fmt = (type(formatStr) == 'string' and formatStr ~= '') and formatStr or '%I:%M:%S %p';
    local now = os.time();
    local targetTime = now;
    if (utcOffsetHours ~= nil) then
        local diff = utcDiff or vanatime.GetUtcDiff();
        targetTime = (now - diff) + (utcOffsetHours * 3600);
    end
    local ok, formatted = pcall(os.date, fmt, targetTime);
    if (ok and type(formatted) == 'string') then
        return formatted;
    end
    return os.date('%H:%M:%S', targetTime);
end

return vanatime;
