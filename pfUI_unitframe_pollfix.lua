-- pfUI Unitframe Poll Fix
--
-- Some Vanilla-compatible clients and server-side bot systems can update the
-- actual target or group health without sending every event expected by pfUI.
-- This component polls the affected unit data at configurable low rates and
-- asks pfUI to redraw only when something changes.

if not pfUI or not pfUI.RegisterModule then return end

local MODULE_NAME = "UnitframePollFix"

-- Migrate settings from the earlier SoloCraft_pfUI_Fix builds.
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
end

-- Add defaults without overwriting existing saved settings.
pfUI:UpdateConfig("disabled", nil, MODULE_NAME, "0")
pfUI:UpdateConfig("unitframepollfix", nil, "target", "1")
pfUI:UpdateConfig("unitframepollfix", nil, "target_poll_rate", "0.20")
pfUI:UpdateConfig("unitframepollfix", nil, "party", "1")
pfUI:UpdateConfig("unitframepollfix", nil, "party_poll_rate", "0.20")
pfUI:UpdateConfig("unitframepollfix", nil, "raid", "1")
pfUI:UpdateConfig("unitframepollfix", nil, "raid_poll_rate", "0.20")

pfUI:RegisterModule(MODULE_NAME, function()
  -- External pfUI modules register after pfUI has booted, so RegisterModule
  -- loads them immediately. Honour the Components disable setting here.
  if C.disabled and C.disabled[MODULE_NAME] == "1" then return end

  pfUI.unitframepollfix = pfUI.unitframepollfix or {}
  local fix = pfUI.unitframepollfix

  fix.frame = fix.frame or CreateFrame("Frame", "pfUnitframePollFix", UIParent)
  fix.targetElapsed = 0
  fix.partyElapsed = 0
  fix.raidElapsed = 0
  fix.lastTargetKey = nil
  fix.partyState = fix.partyState or {}
  fix.raidState = fix.raidState or {}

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

  local function TargetKey()
    if not UnitExists("target") then return "none" end

    if UnitGUID then
      local guid = UnitGUID("target")
      if guid then return "guid:" .. tostring(guid) end
    end

    return "name:" .. tostring(UnitName("target") or "unknown")
  end

  local function UnitState(unit)
    local exists = UnitExists(unit) and 1 or 0
    if exists == 0 then return "0" end

    local hp = UnitHealth(unit) or 0
    local hpmax = UnitHealthMax(unit) or 0
    local level = UnitLevel(unit) or 0

    return "1:" .. hp .. ":" .. hpmax .. ":" .. level
  end

  local function Refresh(frame, mode)
    if frame and pfUI.uf and pfUI.uf.RefreshUnit then
      pfUI.uf:RefreshUnit(frame, mode or "base")
    end
  end

  local function RefreshTarget()
    -- The game target may change even when pfUI misses PLAYER_TARGET_CHANGED.
    local targetKey = TargetKey()

    if targetKey ~= fix.lastTargetKey then
      fix.lastTargetKey = targetKey
      Refresh(pfTarget, "all")
    end
  end

  local function RefreshParty()
    -- Server-side bots can spawn at level 1 and then be levelled to the player.
    -- Health, maximum health and later combat changes can occur without the
    -- UNIT_HEALTH / UNIT_MAXHEALTH events that pfUI normally waits for.
    for i = 1, 4 do
      local unit = "party" .. i
      local frame = getglobal("pfGroup" .. i)
      local state = UnitState(unit)

      if fix.partyState[i] ~= state then
        fix.partyState[i] = state
        Refresh(frame, "base")
      end
    end
  end

  local function RefreshRaid()
    if not pfUI.uf or not pfUI.uf.raid then return end

    -- Raid frames are a reusable visual pool. In collapsed/tank-first layouts,
    -- visual frame N may currently display a completely different raidN unit.
    -- Always use each frame's live .id assignment from pfUI's raid module.
    local maxraid = tonumber(C.unitframes and C.unitframes.maxraid) or 40

    for slot = 1, maxraid do
      local frame = pfUI.uf.raid[slot]

      if frame and frame.id and frame.id > 0 then
        local unit = "raid" .. frame.id
        local state = tostring(frame.id) .. ":" .. UnitState(unit)

        if fix.raidState[frame] ~= state then
          fix.raidState[frame] = state
          Refresh(frame, "base")
        end
      elseif frame then
        fix.raidState[frame] = nil
      end
    end
  end

  fix.frame:SetScript("OnUpdate", function()
    local elapsed = arg1 or 0

    if IsEnabled("target") then
      fix.targetElapsed = fix.targetElapsed + elapsed
      if fix.targetElapsed >= GetPollRate("target_poll_rate", 0.20) then
        fix.targetElapsed = 0
        RefreshTarget()
      end
    else
      fix.targetElapsed = 0
      fix.lastTargetKey = nil
    end

    if IsEnabled("party") then
      fix.partyElapsed = fix.partyElapsed + elapsed
      if fix.partyElapsed >= GetPollRate("party_poll_rate", 0.20) then
        fix.partyElapsed = 0
        RefreshParty()
      end
    else
      fix.partyElapsed = 0
    end

    if IsEnabled("raid") then
      fix.raidElapsed = fix.raidElapsed + elapsed
      if fix.raidElapsed >= GetPollRate("raid_poll_rate", 0.20) then
        fix.raidElapsed = 0
        RefreshRaid()
      end
    else
      fix.raidElapsed = 0
    end
  end)

  DEFAULT_CHAT_FRAME:AddMessage(
    "|cff33ffccpfUI Unitframe Poll Fix|r loaded " ..
    "(target: " .. (IsEnabled("target") and "on" or "off") ..
    "; party: " .. (IsEnabled("party") and "on" or "off") ..
    "; raid: " .. (IsEnabled("raid") and "on" or "off") .. ")."
  )
end)

-- Add a dedicated settings page. The standard Components -> Modules page will
-- also list UnitframePollFix automatically because it is registered as a module.
if pfUI.gui and pfUI.gui.CreateGUIEntry and pfUI.gui.CreateConfig then
  local pollRates = {
    "0.05:0.05 seconds (20 times/sec)",
    "0.10:0.10 seconds (10 times/sec)",
    "0.20:0.20 seconds (Recommended)",
    "0.33:0.33 seconds (3 times/sec)",
    "0.50:0.50 seconds (2 times/sec)",
    "1.00:1.00 second"
  }

  pfUI.gui.CreateGUIEntry("Components", "Unitframe Poll Fix", function()
    pfUI.gui.CreateConfig(nil, "Unitframe Polling Compatibility", nil, nil, "header")

    pfUI.gui.CreateConfig(
      function()
        if pfUI.unitframepollfix then
          pfUI.unitframepollfix.lastTargetKey = nil
          pfUI.unitframepollfix.targetElapsed = 0
        end
      end,
      "Enable Target Frame Fix",
      pfUI_config.unitframepollfix,
      "target",
      "checkbox"
    )

    pfUI.gui.CreateConfig(
      function()
        if pfUI.unitframepollfix then
          pfUI.unitframepollfix.targetElapsed = 0
        end
      end,
      "Target Polling Rate",
      pfUI_config.unitframepollfix,
      "target_poll_rate",
      "dropdown",
      pollRates
    )

    pfUI.gui.CreateConfig(nil, "Party Frames", nil, nil, "header")

    pfUI.gui.CreateConfig(
      function()
        if pfUI.unitframepollfix then
          pfUI.unitframepollfix.partyState = {}
          pfUI.unitframepollfix.partyElapsed = 0
        end
      end,
      "Enable Party Frame Fix",
      pfUI_config.unitframepollfix,
      "party",
      "checkbox"
    )

    pfUI.gui.CreateConfig(
      function()
        if pfUI.unitframepollfix then
          pfUI.unitframepollfix.partyElapsed = 0
        end
      end,
      "Party Polling Rate",
      pfUI_config.unitframepollfix,
      "party_poll_rate",
      "dropdown",
      pollRates
    )

    pfUI.gui.CreateConfig(nil, "Raid Frames", nil, nil, "header")

    pfUI.gui.CreateConfig(
      function()
        if pfUI.unitframepollfix then
          pfUI.unitframepollfix.raidState = {}
          pfUI.unitframepollfix.raidElapsed = 0
        end
      end,
      "Enable Raid Frame Fix",
      pfUI_config.unitframepollfix,
      "raid",
      "checkbox"
    )

    pfUI.gui.CreateConfig(
      function()
        if pfUI.unitframepollfix then
          pfUI.unitframepollfix.raidElapsed = 0
        end
      end,
      "Raid Polling Rate",
      pfUI_config.unitframepollfix,
      "raid_poll_rate",
      "dropdown",
      pollRates
    )

    pfUI.gui.CreateConfig(
      nil,
      "Each fix runs independently and refreshes only when its unit data changes. Enable or disable the whole component under Components > Modules.",
      nil,
      nil,
      "warning"
    )
  end)
end
