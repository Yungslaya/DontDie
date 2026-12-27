-- Don't Die: is this mob a bad idea? CAREFUL or DON'T, with the reason. It never says a fight is safe.
local _, DD = ...
local ask = DD.Ask

-- Everything known about a mob, as plain values. A missing value means "not known".
function DD.Look(unit)
    if ask(UnitExists, unit) ~= true or ask(UnitCanAttack, "player", unit) ~= true then return nil end
    if ask(UnitIsDead, unit) ~= false or ask(UnitIsPlayer, unit) ~= false then return nil end
    if ask(UnitPlayerControlled, unit) == true then return nil end       -- a player's pet
    local level, mine = ask(UnitLevel, unit), ask(UnitLevel, "player")
    if type(level) ~= "number" or type(mine) ~= "number" then return nil end
    local guid = ask(UnitGUID, unit)
    return {
        level = level, mine = mine,
        class = ask(UnitClassification, unit),
        name = ask(UnitName, unit),
        guid = guid,
        id = guid and C_CreatureInfo and ask(C_CreatureInfo.GetCreatureID, guid) or nil,
        onMe = DD.OnMe(unit) == true,
        zone = ask(GetZoneText),
    }
end

-- The score. o: group (people with you), others (more mobs already on you).
-- Returns "dont" | "careful" | nil (nothing to say), { reasons, worst first }
function DD.Judge(m, o)
    o = o or {}
    local group, others = o.group or 1, o.others or 0
    local gap = m.level < 0 and 10 or m.level - m.mine
    local why, score = {}, 0
    local function add(points, text)
        score = score + points
        why[#why + 1] = { points, #why, text }
    end

    if m.level < 0 then add(4, "Skull: far above you")
    elseif gap >= 5 then add(4, gap .. " levels above you")
    elseif gap >= 3 then add((gap == 4 and group < 3) and 4 or gap - 1, gap .. " levels above you")
    elseif gap == 2 then add(1, "2 levels above you") end

    if m.class == "worldboss" then
        add(6, "World boss")
    elseif (m.class == "elite" or m.class == "rareelite") and gap > -10 then
        if group >= 3 then add(gap >= 3 and 4 or 2, "Elite")
        elseif group == 2 then add(gap >= -3 and 3 or 2, "Elite, for a full group")
        else add(gap >= -5 and 4 or 2, "Elite, for a group") end
    elseif m.class == "rare" and gap > -6 then
        add(2, "Rare, often stronger")
    end

    if gap > -6 then
        local before = score
        local times = DD.TimesKilledBy(m.id, m.name)
        if times > 0 then
            add(times >= 2 and 2 or 1, times == 1 and "Killed you before" or ("Killed you " .. times .. " times"))
        end
        local k = m.name and DD.KILLERS[m.name]
        if k and k[1] == m.zone and m.mine <= k[3] + 1 then add(2, "Known killer") end
        -- Your past alone never turns a mob of your level into DON'T.
        if gap <= 0 then score = math.min(score, before + 2) end
    end

    if others >= 2 then add(4, others .. " already on you")
    elseif others == 1 then add(1, "1 already on you") end

    table.sort(why, function(a, b)
        if a[1] ~= b[1] then return a[1] > b[1] end
        return a[2] < b[2]
    end)
    local out = {}
    for _, r in ipairs(why) do if r[1] > 0 then out[#out + 1] = r[3] end end
    return score >= 4 and "dont" or score >= 2 and "careful" or nil, out
end

---------------------------------------------------------------------------
-- The card
---------------------------------------------------------------------------
local card = DD.NewHud("call", "Danger call", 250, 98, 330, 130)
card.word = DD.Text(card, 30, "title", DD.RED)
card.word:SetPoint("TOP", 0, -14)
card.why = DD.Text(card, 14)
card.why:SetPoint("TOPLEFT", 12, -51)
card.why:SetPoint("TOPRIGHT", -12, -51)
card.why:SetJustifyH("CENTER")
card.why:SetSpacing(3)

local WORD = {
    dont = { "DON'T", DD.RED },
    careful = { "CAREFUL", DD.ORANGE },
}
local shown
local function paint(call, why)
    local text = why[1] and (why[2] and (why[1] .. "\n" .. why[2]) or why[1]) or ""
    local key = call .. text
    if shown == key then return end
    shown = key
    card.word:SetText(WORD[call][1])
    card.word:SetTextColor(unpack(WORD[call][2]))
    card.why:SetText(text)
    card:SetHeight(why[2] and 98 or 80)
end
function card:Example() shown = nil; paint("dont", { "5 levels above you", "Killed you 2 times" }) end

-- Level and rank of mobs you looked at, for the death report.
local seen, seenN = {}, 0
function DD.Seen(guid) return guid and seen[guid] or nil end
local function remember(m)
    if not m.guid or seen[m.guid] then return end
    if seenN >= 300 then seen, seenN = {}, 0 end
    seen[m.guid] = { level = m.level, class = m.class }
    seenN = seenN + 1
end

local calledFor
local function look()
    DD.now = nil
    if DD.moving then return end
    local m
    if not DD.IsDead() then
        if not DD.InFight() then m = DD.Look("mouseover") end
        m = m or DD.Look("target")
    end
    if m then remember(m) end
    -- Dungeons and raids are full of elites on purpose, so the call stays quiet there.
    if not m or not DD.set.call or DD.InInstance() then
        calledFor = nil
        card:Hide()
        return
    end
    local others = DD.onMe or 0
    -- Take the target out of the count, but only if it was in it.
    if m.onMe and others > 0 and DD.WasCounted(m.guid) then others = others - 1 end
    local call, why = DD.Judge(m, { group = DD.GroupSize(), others = others })
    if not call then
        calledFor = nil
        card:Hide()
        return
    end
    paint(call, why)
    DD.now = { word = WORD[call][1], color = WORD[call][2], name = m.name, text = card.why:GetText() }
    card:SetShown(not DD.LifeShown())           -- the open window says it already
    local who = m.guid or (m.name or "?") .. m.level
    if call == "dont" and calledFor ~= who and not m.onMe then DD.Sound("call", 5) end
    calledFor = call == "dont" and who or nil
end
function DD.UpdateCall()
    local function said() return DD.now and DD.now.word .. (DD.now.name or "") .. DD.now.text end
    local was = said()
    look()
    if was ~= said() then DD.RefreshWindow() end
end
DD.On("PLAYER_TARGET_CHANGED", function() if DD.ready then DD.UpdateCall() end end)
DD.On("UPDATE_MOUSEOVER_UNIT", function() if DD.ready then DD.UpdateCall() end end)
DD.Every(0.3, function() DD.UpdateCall() end)

---------------------------------------------------------------------------
-- Zone tip: the known killers around your level. Once per zone each time you log in.
---------------------------------------------------------------------------
function DD.ZoneKillers(zone, level)
    local list = {}
    for name, k in pairs(DD.KILLERS) do
        if k[1] == zone and level >= k[2] - 2 and level <= k[3] + 1 then list[#list + 1] = name end
    end
    table.sort(list, function(a, b)
        local x, y = DD.KILLERS[a], DD.KILLERS[b]
        if x[3] ~= y[3] then return x[3] > y[3] end          -- the toughest first
        return a < b
    end)
    return list
end
local told = {}
local function zoneTip()
    if not (DD.ready and DD.set.zone) or DD.InInstance() or DD.IsDead() then return end
    local zone, level = ask(GetZoneText), ask(UnitLevel, "player")
    if not zone or zone == "" or not level or told[zone] then return end
    local list = DD.ZoneKillers(zone, level)
    if #list == 0 then return end
    told[zone] = true
    DD.Note(zone:upper(), "Known killers: " .. table.concat(list, ", ", 1, math.min(3, #list)), 10)
end
DD.On("ZONE_CHANGED_NEW_AREA", function() C_Timer.After(2, zoneTip) end)
DD.On("PLAYER_ENTERING_WORLD", function() C_Timer.After(6, zoneTip) end)
