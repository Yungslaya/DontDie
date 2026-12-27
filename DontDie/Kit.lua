-- Don't Die: what is in your bags before you leave town.
local _, DD = ...
local ask, plain = DD.Ask, DD.plain

local function have(id) return ask(C_Item and C_Item.GetItemCount, id) end         -- nil = not known
-- Can the game tell us about the bags right now?
local function known() return ask(C_Item and C_Item.GetItemCount, 118) ~= nil and ask(C_Container and C_Container.GetContainerNumSlots, 0) ~= nil end

-- First item in a list that is in your bags.
function DD.BestOf(ids)
    for _, id in ipairs(ids) do if (have(id) or 0) > 0 then return id end end
end
function DD.BestPotion()
    local level = ask(UnitLevel, "player") or 1
    for _, p in ipairs(DD.POTIONS) do if level >= p[2] and (have(p[1]) or 0) > 0 then return p[1] end end
end

local function countOf(ids)
    local n = 0
    for _, id in ipairs(ids) do
        local c = have(id)
        if not c then return nil end
        n = n + c
    end
    return n
end

-- nil when any slot can't be read.
local function food()
    local n = 0
    for bag = 0, 4 do
        local slots = ask(C_Container and C_Container.GetContainerNumSlots, bag)
        if not slots then return nil end
        for slot = 1, slots do
            local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if not ok or DD.secret(info) then return nil end
            if type(info) == "table" then
                local id = not DD.sectable(info) and plain(info.itemID)
                if not id then return nil end
                local good, _, _, _, _, _, class, sub = pcall(C_Item.GetItemInfoInstant, id)
                class, sub = plain(class), plain(sub)
                if not (good and class and sub) then return nil end
                if class == 0 and sub == 5 then n = n + (plain(info.stackCount) or 1) end
            end
        end
    end
    return n
end

-- Worst piece of gear, 0 to 100. nil when nothing you wear wears out, or it is not known.
local function gear()
    local worst
    for slot = 1, 18 do
        local cur, max = ask(GetInventoryItemDurability, slot)
        if cur and max and max > 0 then
            local pct = math.floor(cur / max * 100)
            if not worst or pct < worst then worst = pct end
        end
    end
    return worst
end

-- Rows for the This life card. bad = worth fixing before you go. note = short word for the leaving-town tip.
function DD.Kit()
    if not known() then return {} end
    local _, class = UnitClass("player")
    local level = ask(UnitLevel, "player") or 1
    local usable = {}
    for _, p in ipairs(DD.POTIONS) do if level >= p[2] then usable[#usable + 1] = p[1] end end
    local potions = countOf(usable)
    local bandages, meals, worst = countOf(DD.BANDAGES), food(), gear()
    local function show(n) return n and tostring(n) or "-" end      -- "-" = not known, and never a warning
    local rows = {
        { name = "Healing potions", value = show(potions), bad = potions == 0, quiet = not potions, note = "no healing potion" },
        { name = "Bandages", value = show(bandages), bad = false, quiet = not bandages or bandages == 0 },
        { name = "Food and drink", value = show(meals), bad = meals == 0, quiet = not meals, note = "no food" },
        { name = "Worst gear", value = worst and (worst .. "%") or "-", quiet = worst == nil, bad = worst ~= nil and worst < 30,
          note = worst and ("gear at " .. worst .. "%") },
    }
    if class == "WARLOCK" and level >= 10 then
        local stones = countOf(DD.HEALTHSTONES)
        table.insert(rows, 2, { name = "Healthstone", value = show(stones), bad = stones == 0, quiet = not stones, note = "no healthstone" })
    end
    return rows
end

-- Leaving an inn or city with something missing: one tip, at most every 15 minutes.
local resting, last
function DD.CheckLeaving()
    local now = ask(IsResting)
    if now == nil then return end
    local left = resting == true and now == false
    resting = now
    if not left or not DD.set.kit or DD.InInstance() or DD.IsDead() then return end
    if last and GetTime() - last < 900 then return end
    local miss = {}
    for _, r in ipairs(DD.Kit()) do if r.bad then miss[#miss + 1] = r.note end end
    if #miss == 0 then return end
    last = GetTime()
    local text = table.concat(miss, ", ")
    DD.Note("BEFORE YOU GO", text:sub(1, 1):upper() .. text:sub(2), 10)
end
DD.On("PLAYER_UPDATE_RESTING", function() if DD.ready then DD.CheckLeaving() end end)
DD.On("PLAYER_ENTERING_WORLD", function() resting = ask(IsResting) end)
