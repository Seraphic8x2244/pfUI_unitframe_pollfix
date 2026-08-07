-- pfUI Unitframe Poll Fix
--
-- Some Vanilla-compatible clients and server-side bot systems can update unit
-- data without sending every event expected by pfUI. This component discovers
-- pfUI unitframes and polls their identity, health and power state at configurable low
-- rates, asking pfUI to redraw only when something actually changes.

if not pfUI or not pfUI.RegisterModule then return end

local MODULE_NAME = "UnitframePollFix"

-- Migrate settings from earlier SoloCraft_pfUI_Fix builds.
if pfUI_config then
  if pfUI_config.solocraftfix and not pfUI_config.unitframepollfix then
    pfUI_config.unitframepollfix = {}
    for key, value in pairs(pfUI_config.solocraftfix) do
      pfUI_config.unitframepollfix[key] = value
    end
  end

  if pfUI_config.disabled and
     pfUI_config.disabled.SoloCraftFix and
     pfUI_config.disabled[MODULE_NAME] == nil then
    pfUI_config.disabled[MODULE_NAME] = pfUI_config.disabled.SoloCraftFix
  end

  -- Migrate the v1.3 target / party / raid settings into the broader
  -- single / group / raid categories without overwriting newer values.
  local old = pfUI_config.unitframepollfix
  if old then
    if old.single == nil and old.target ~= nil then old.single = old.target end
    if old.single_poll_rate == nil and old.target_poll_rate ~= nil then
      old.single_poll_rate = old.target_poll_rate
    end

    if old.group == nil and old.party ~= nil then old.group = old.party end
    if old.group_poll_rate == nil and old.party_poll_rate ~= nil then
      old.group_poll_rate = old.party_poll_rate
    end
  end
end

-- Add defaults without overwriting existing saved settings.
pfUI:UpdateConfig("disabled", nil, MODULE_NAME, "0")
pfUI:UpdateConfig("unitframepollfix", nil, "single", "1")
pfUI:UpdateConfig("unitframepollfix", nil, "single_poll_rate", "0.10")
pfUI:UpdateConfig("unitframepollfix", nil, "group", "1")
pfUI:UpdateConfig("unitframepollfix", nil, "group_poll_rate", "0.20")
pfUI:UpdateConfig("unitframepollfix", nil, "raid", "1")
pfUI:UpdateConfig("unitframepollfix", nil, "raid_poll_rate", "0.33")

pfUI:RegisterModule(MODULE_NAME, function()
  -- External pfUI modules register after pfUI has booted, so RegisterModule
  -- loads them immediately. Honour the Components disable setting here.
  if C.disabled and C.disabled[MODULE_NAME] == "1" then return end

  pfUI.unitframepollfix = pfUI.unitframepollfix or {}
  local fix = pfUI.unitframepollfix

  fix.frame = fix.frame or CreateFrame("Frame", "pfUnitframePollFix", UIParent)
  fix.singleElapsed = 0
  fix.groupElapsed = 0
  fix.raidElapsed = 0
  fix.frameState = fix.frameState or {}

  local function IsEnabled(setting)
    return C.unitframepollfix and C.unitframepollfix[setting] == "1"
  end

  local function GetPollRate(setting, fallback)
    local rate = tonumber(C.unitframepollfix and C.unitframepollfix[setting]) or fallback or 0.20

    -- Guard against accidental invalid values edited into SavedVariables.
    if rate < 0.05 then rate = 0.05 end
    if rate > 2.00 then rate = 2.00 end

    return rate
  end

  local function Refresh(frame, mode)
    if frame and pfUI.uf and pfUI.uf.RefreshUnit then
      pfUI.uf:RefreshUnit(frame, mode or "base")
    end
  end

  local function FrameUnit(frame)
    if not frame or not frame.label or frame.label == "" then return nil end
    return tostring(frame.label) .. tostring(frame.id or "")
  end

  local function GetIdentity(unit)
    if not unit or not UnitExists(unit) then return "none" end

    if UnitGUID then
      local guid = UnitGUID(unit)
      if guid then return "guid:" .. tostring(guid) end
    end

    return "name:" .. tostring(UnitName(unit) or "unknown")
  end

  local function ReadState(frame)
    local unit = FrameUnit(frame)
    if not unit then return nil end

    if not UnitExists(unit) then
      return {
        unit = unit,
        identity = "none",
        hp = 0,
        hpmax = 0,
        level = 0,
        power = 0,
        powermax = 0,
        powertype = -1,
      }
    end

    -- Prefer pfUI's own stats helper so the poller reads the exact same
    -- health/power source that pfUI uses to draw its base unitframe.
    local hp, hpmax, power, powermax, powertype
    if pfUI.api and pfUI.api.GetUnitStats then
      hp, hpmax, power, powermax, powertype = pfUI.api.GetUnitStats(unit)
    else
      -- Compatibility fallback for pfUI forks without GetUnitStats.
      hp = UnitHealth(unit) or 0
      hpmax = UnitHealthMax(unit) or 0
      powertype = UnitPowerType and (UnitPowerType(unit) or 0) or 0

      if UnitPower and UnitPowerMax then
        power = UnitPower(unit, powertype) or 0
        powermax = UnitPowerMax(unit, powertype) or 0
      else
        -- Vanilla UnitMana/UnitManaMax represent the unit's active resource
        -- even when that resource is rage or energy.
        power = UnitMana and (UnitMana(unit) or 0) or 0
        powermax = UnitManaMax and (UnitManaMax(unit) or 0) or 0
      end
    end

    return {
      unit = unit,
      identity = GetIdentity(unit),
      hp = hp or 0,
      hpmax = hpmax or 0,
      level = UnitLevel(unit) or 0,
      power = power or 0,
      powermax = powermax or 0,
      powertype = powertype or 0,
    }
  end

  local function SameIdentity(a, b)
    return a and b and a.unit == b.unit and a.identity == b.identity
  end

  local function SameBaseState(a, b)
    return a and b and
      a.hp == b.hp and
      a.hpmax == b.hpmax and
      a.level == b.level and
      a.power == b.power and
      a.powermax == b.powermax and
      a.powertype == b.powertype
  end

  local function UpdateFrame(frame)
    local state = ReadState(frame)
    if not state then return end

    local previous = fix.frameState[frame]
    fix.frameState[frame] = state

    -- A different unit (or a unit appearing/disappearing) needs a full redraw
    -- so names, portraits, auras and visibility follow the new assignment.
    if not SameIdentity(previous, state) then
      Refresh(frame, "all")
      return
    end

    -- Health, level, power or power-type changes only require pfUI's base refresh path.
    if not SameBaseState(previous, state) then
      Refresh(frame, "base")
    end
  end

  -- Raid membership is determined from pfUI's raid frame pools rather than the
  -- frame's current label. This matters when raidforgroup temporarily assigns
  -- raid-grid frames to player/party unit tokens.
  local function IsRaidFrame(frame)
    if not pfUI.uf or not pfUI.uf.raid then return false end

    local maxraid = tonumber(C.unitframes and C.unitframes.maxraid) or 40
    for i = 1, maxraid do
      if pfUI.uf.raid[i] == frame then return true end
      if pfUI.uf.raid.pets and pfUI.uf.raid.pets[i] == frame then return true end
    end

    return false
  end

  -- Group membership is determined from pfUI's party frame structure and
  -- includes the optional party target and party pet frames.
  local function IsGroupFrame(frame)
    if not pfUI.uf or not pfUI.uf.group then return false end

    for i = 0, 4 do
      local group = pfUI.uf.group[i]
      if group then
        if group == frame then return true end
        if group.target == frame then return true end
        if group.pet == frame then return true end
      end
    end

    return false
  end

  -- Classification rule: raid first, then group; every other registered pfUI
  -- unitframe automatically falls back to the single-unit category.
  local function FrameCategory(frame)
    if IsRaidFrame(frame) then return "raid" end
    if IsGroupFrame(frame) then return "group" end
    return "single"
  end

  local function PollCategory(category)
    if not pfUI.uf or not pfUI.uf.frames then return end

    for _, frame in ipairs(pfUI.uf.frames) do
      if frame and FrameCategory(frame) == category then
        UpdateFrame(frame)
      end
    end
  end

  local function ClearCategoryState(category)
    if not pfUI.uf or not pfUI.uf.frames then return end

    for _, frame in ipairs(pfUI.uf.frames) do
      if frame and FrameCategory(frame) == category then
        fix.frameState[frame] = nil
      end
    end
  end

  -- Expose this for the settings callbacks below.
  fix.ClearCategoryState = ClearCategoryState

  fix.frame:SetScript("OnUpdate", function()
    local elapsed = arg1 or 0

    if IsEnabled("single") then
      fix.singleElapsed = fix.singleElapsed + elapsed
      if fix.singleElapsed >= GetPollRate("single_poll_rate", 0.10) then
        fix.singleElapsed = 0
        PollCategory("single")
      end
    else
      fix.singleElapsed = 0
    end

    if IsEnabled("group") then
      fix.groupElapsed = fix.groupElapsed + elapsed
      if fix.groupElapsed >= GetPollRate("group_poll_rate", 0.20) then
        fix.groupElapsed = 0
        PollCategory("group")
      end
    else
      fix.groupElapsed = 0
    end

    if IsEnabled("raid") then
      fix.raidElapsed = fix.raidElapsed + elapsed
      if fix.raidElapsed >= GetPollRate("raid_poll_rate", 0.33) then
        fix.raidElapsed = 0
        PollCategory("raid")
      end
    else
      fix.raidElapsed = 0
    end
  end)

  DEFAULT_CHAT_FRAME:AddMessage(
    "|cff33ffccpfUI Unitframe Poll Fix|r loaded " ..
    "(single: " .. (IsEnabled("single") and "on" or "off") ..
    "; group: " .. (IsEnabled("group") and "on" or "off") ..
    "; raid: " .. (IsEnabled("raid") and "on" or "off") .. ")."
  )
end)

-- Add a dedicated settings page. The standard Components -> Modules page will
-- also list UnitframePollFix automatically because it is registered as a module.
if pfUI.gui and pfUI.gui.CreateGUIEntry and pfUI.gui.CreateConfig then
  local singlePollRates = {
    "0.05:0.05 seconds (20 times/sec)",
    "0.10:0.10 seconds (Default)",
    "0.20:0.20 seconds (5 times/sec)",
    "0.33:0.33 seconds (3 times/sec)",
    "0.50:0.50 seconds (2 times/sec)",
    "1.00:1.00 second"
  }

  local groupPollRates = {
    "0.05:0.05 seconds (20 times/sec)",
    "0.10:0.10 seconds (10 times/sec)",
    "0.20:0.20 seconds (Default)",
    "0.33:0.33 seconds (3 times/sec)",
    "0.50:0.50 seconds (2 times/sec)",
    "1.00:1.00 second"
  }

  local raidPollRates = {
    "0.05:0.05 seconds (20 times/sec)",
    "0.10:0.10 seconds (10 times/sec)",
    "0.20:0.20 seconds (5 times/sec)",
    "0.33:0.33 seconds (Default)",
    "0.50:0.50 seconds (2 times/sec)",
    "1.00:1.00 second"
  }

  local function ResetCategory(category)
    if not pfUI.unitframepollfix then return end

    if category == "single" then
      pfUI.unitframepollfix.singleElapsed = 0
    elseif category == "group" then
      pfUI.unitframepollfix.groupElapsed = 0
    elseif category == "raid" then
      pfUI.unitframepollfix.raidElapsed = 0
    end

    if pfUI.unitframepollfix.ClearCategoryState then
      pfUI.unitframepollfix.ClearCategoryState(category)
    end
  end

  pfUI.gui.CreateGUIEntry("Components", "Unitframe Poll Fix", function()
    pfUI.gui.CreateConfig(nil, "Unitframe Polling Compatibility", nil, nil, "header")

    pfUI.gui.CreateConfig(nil, "Single Unit Frames", nil, nil, "header")
    pfUI.gui.CreateConfig(
      function() ResetCategory("single") end,
      "Enable Single Unit Frame Fix",
      pfUI_config.unitframepollfix,
      "single",
      "checkbox"
    )
    pfUI.gui.CreateConfig(
      function() ResetCategory("single") end,
      "Single Unit Polling Rate",
      pfUI_config.unitframepollfix,
      "single_poll_rate",
      "dropdown",
      singlePollRates
    )

    pfUI.gui.CreateConfig(nil, "Group Unit Frames", nil, nil, "header")
    pfUI.gui.CreateConfig(
      function() ResetCategory("group") end,
      "Enable Group Unit Frame Fix",
      pfUI_config.unitframepollfix,
      "group",
      "checkbox"
    )
    pfUI.gui.CreateConfig(
      function() ResetCategory("group") end,
      "Group Unit Polling Rate",
      pfUI_config.unitframepollfix,
      "group_poll_rate",
      "dropdown",
      groupPollRates
    )

    pfUI.gui.CreateConfig(nil, "Raid Unit Frames", nil, nil, "header")
    pfUI.gui.CreateConfig(
      function() ResetCategory("raid") end,
      "Enable Raid Unit Frame Fix",
      pfUI_config.unitframepollfix,
      "raid",
      "checkbox"
    )
    pfUI.gui.CreateConfig(
      function() ResetCategory("raid") end,
      "Raid Unit Polling Rate",
      pfUI_config.unitframepollfix,
      "raid_poll_rate",
      "dropdown",
      raidPollRates
    )

    pfUI.gui.CreateConfig(
      nil,
      "Frames are discovered automatically from pfUI. Raid and group frames use their own rates; every other registered unitframe falls back to the Single Unit Frames rate.",
      nil,
      nil,
      "warning"
    )
  end)
end
