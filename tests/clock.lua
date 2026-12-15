-- From the addon root, run luajit tests/clock.lua with TZ=EST5EDT to exercise DST.
local time = require('vanatime');
local winter, summer = 1768478400, 1784116800; -- 12:00 UTC on Jan 15 and Jul 15, 2026.
for _, now in ipairs({ winter, summer }) do
    assert(time.FormatEarthClock('%H:%M', nil, now) == os.date('%H:%M', now));
    assert(time.FormatEarthClock('%H:%M', 0, now) == '12:00');
    assert(time.FormatEarthClock('%H:%M', 5.75, now) == '17:45');
    assert(time.FormatEarthClock('%H:%M', -3.5, now) == '08:30');
    assert(time.FormatEarthClock('%d %H:%M', 12.75, now) == '16 00:45');
end

local day = 3456;
local function checkTimer(snap, key, expected)
    local active = key .. '_moon_active';
    assert(snap[active] == expected);
    local wait = expected and snap[key .. '_moon_remaining'] or snap['sec_to_' .. key .. '_moon'];
    assert(wait > 0);
    assert(time.ComputeFromEpochSeconds(snap.raw + wait - 1)[active] == expected);
    assert(time.ComputeFromEpochSeconds(snap.raw + wait)[active] ~= expected);
end

for d = 0, 83 do
    for _, second in ipairs({ 0, day - 1 }) do
        local snap = time.ComputeFromEpochSeconds(d * day + second);
        local index = (d + 38) % 84 + 1;
        assert(snap.moon_index == index);
        assert(snap.sec_to_next_day == day - second);
        checkTimer(snap, 'full', index >= 81 or index <= 3);
        checkTimer(snap, 'new', index >= 39 and index <= 45);
        assert((snap.moon_phase == 'Full Moon') == snap.full_moon_active);
        assert((snap.moon_phase == 'New Moon') == snap.new_moon_active);
    end
end
assert(time.MoonPhasePercent[1] == 100 and time.MoonPhasePercent[43] == 0);

-- No Ashita or graphics device is needed to exercise the HUD data path.
package.loaded.imgui = {};
local display = require('display');
local cfg = {
    show_custom_clocks = true,
    clocks = { { name = 'UTC', offset = 0 } },
    earth_format = '%H:%M:%S',
};
local calls = 0;
local snapshot = time.GetSnapshot;
time.GetSnapshot = function (now)
    calls = calls + 1;
    return snapshot(now);
end
local segments = display.GetSegments(cfg, summer);
for frame = 1, 60 do
    assert(display.GetSegments(cfg, summer) == segments);
end
assert(calls == 1 and segments[1].value == '12:00:00');
cfg.clocks[1].offset = 5.75;
display.Invalidate();
assert(display.GetSegments(cfg, summer)[1].value == '17:45:00');
assert(display.GetSegments(cfg, summer + 1)[1].value == '17:45:01');
assert(calls == 3);
print('Clock tests passed. Local winter/summer hours:', os.date('%H', winter), os.date('%H', summer));
