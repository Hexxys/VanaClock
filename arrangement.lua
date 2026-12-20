-- Keep hidden items in the saved order so changing visibility is reversible.
local arrangement = {};
local defaults = { 'time', 'date', 'day', 'moon', 'next_day', 'full', 'new', 'local' };

function arrangement.ClockId(name)
    return 'clock:' .. name:lower();
end

-- Reconcile old settings, new clocks and removals without relying on display labels.
function arrangement.Order(cfg)
    local known, ids, result = {}, {}, {};
    local function include(id)
        if (not known[id]) then
            known[id] = true;
            ids[#ids + 1] = id;
        end
    end
    for _, id in ipairs(defaults) do include(id); end
    for _, clock in ipairs(cfg.clocks or {}) do
        if (type(clock) == 'table' and type(clock.name) == 'string') then
            include(arrangement.ClockId(clock.name));
        end
    end
    if (type(cfg.arrangement) == 'table') then
        for _, row in ipairs(cfg.arrangement) do
            if (type(row) == 'table' and known[row.id]) then
                result[#result + 1] = { id = row.id, rule = row.rule == true };
                known[row.id] = nil;
            end
        end
    end
    for _, id in ipairs(ids) do
        if (known[id]) then result[#result + 1] = { id = id, rule = false }; end
    end
    return result;
end

-- Rearrange only the visible slots. Hidden rows keep their exact positions.
function arrangement.Move(cfg, visible, id, destination)
    local shown, slots, rows = {}, {}, {};
    for _, row in ipairs(visible) do shown[row.id] = true; end
    local from, to;
    for i, row in ipairs(cfg.arrangement) do
        if (shown[row.id]) then
            slots[#slots + 1] = i;
            rows[#rows + 1] = row;
            if (row.id == id) then from = #rows; end
            if (row.id == destination) then to = #rows; end
        end
    end
    if (not from or not to or from == to) then return false; end
    table.insert(rows, to, table.remove(rows, from));
    for i, slot in ipairs(slots) do cfg.arrangement[slot] = rows[i]; end
    return true;
end

return arrangement;
