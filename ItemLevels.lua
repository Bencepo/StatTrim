-- StatTrim item levels (#33): the item level on gear in the character window and, switched on
-- per place, in the inspect window, the bags, at merchants and in the loot window; the average
-- item level as a stat row that StatTrim hides and moves like the game's own rows.
-- Overlays only: a number on top of the game's buttons, through hooksecurefunc / HookScript.

local _, ns = ...
local pairs, next, select, type, floor, pcall = pairs, next, select, type, math.floor, pcall
local format = string.format
local L = ns.L

-- the row's name as StatTrim's key (saved: hidden, order), English in every language
local ROW_LABEL = "Item Level"
ns.ILVL_ROW = ROW_LABEL
-- the places with a switch, and whether each is on before the player chooses
local DEFAULTS = { char = true, inspect = false, bags = false, merchant = false, loot = false, row = true }
-- slots counted for the average: every gear slot but shirt (4) and tabard (19)
local AVG_SLOTS = { 1, 2, 3, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18 }
local CHAR_SLOTS = { "Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet",
  "Finger0", "Finger1", "Trinket0", "Trinket1", "MainHand", "SecondaryHand", "Ranged" }
local NO_LEVEL_LOC = { [""] = true, INVTYPE_NON_EQUIP_IGNORE = true, INVTYPE_NON_EQUIP = true, INVTYPE_BODY = true,
  INVTYPE_TABARD = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true }

local cfg -- StatTrimDB.itemLevels
local cache, cacheN = {}, 0 -- link -> { level, quality } or false (no item level)
-- Items whose data was not loaded yet: link -> tries. Each try is a refresh of every place, after
-- GET_ITEM_INFO_RECEIVED for one of these items or after a short timer; at most MAX_TRIES per link.
local tries, wantID, MAX_TRIES = {}, {}, 10
local overlays = {} -- button -> place
local Later -- set below: a refresh of every place once item data may be there
local function Global(name) return _G[name] end

local function Pub(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end

local function On(place)
  if not cfg then return DEFAULTS[place] end
  local v = cfg[place]
  if v == nil then return DEFAULTS[place] end
  return v
end

-- the C_Item functions, else the older globals of the same name (looked up by name)
local function Api(name) return (C_Item and C_Item[name]) or _G[name] end
local GetInfoInstant = Api("GetItemInfoInstant")
local GetInfo = Api("GetItemInfo")
local GetDetailed = Api("GetDetailedItemLevelInfo")
local QualityColor = Api("GetItemQualityColor")

-- level, quality of an item link; nil for items without an item level or without data yet
local function LevelOf(link)
  link = Pub(link)
  if type(link) ~= "string" then return nil end
  local c = cache[link]
  if c ~= nil then
    if c then return c[1], c[2] end
    return nil
  end
  local _, _, _, loc, _, classID = GetInfoInstant(link)
  if not loc then return nil end
  if NO_LEVEL_LOC[loc] or (classID ~= 2 and classID ~= 4) then
    cache[link] = false
    return nil
  end
  local name, _, rawQuality, base = GetInfo(link)
  if not name then
    -- not loaded yet: ask for it and paint again once it arrives (or a little later), so the
    -- number shows right away instead of after the next bag or window update (Ben, Dec 2026)
    local n = (tries[link] or 0) + 1
    tries[link] = n
    if n <= MAX_TRIES then
      local id = GetInfoInstant(link)
      if id then
        wantID[id] = true
        if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
      end
      if Later then Later() end
    end
    return nil
  end
  tries[link] = nil
  local level = GetDetailed and Pub((GetDetailed(link))) or Pub(base)
  local q = Pub(rawQuality)
  if not level or level <= 0 then
    cache[link] = false
    return nil
  end
  if cacheN > 4000 then cache, cacheN = {}, 0 end
  cacheN = cacheN + 1
  cache[link] = { level, q }
  return level, q
end

---------------------------------------------------------------------------
-- The number on a button
---------------------------------------------------------------------------
-- Where the number sits on the icon (Ben, Dec 2026): one of nine points, a little inside the edge.
ns.ILVL_OFFSETS = {
  TOPLEFT = { 2, -2 }, TOP = { 0, -2 }, TOPRIGHT = { -1, -2 },
  LEFT = { 2, 0 }, CENTER = { 0, 0 }, RIGHT = { -1, 0 },
  BOTTOMLEFT = { 2, 2 }, BOTTOM = { 0, 2 }, BOTTOMRIGHT = { -1, 2 },
}
ns.ILVL_POSITIONS = {
  { "TOPLEFT", L["Top left"] }, { "TOP", L["Top"] }, { "TOPRIGHT", L["Top right"] },
  { "LEFT", L["Left"] }, { "CENTER", L["Centre"] }, { "RIGHT", L["Right"] },
  { "BOTTOMLEFT", L["Bottom left"] }, { "BOTTOM", L["Bottom"] }, { "BOTTOMRIGHT", L["Bottom right"] },
}
function ns.ILvlPos()
  local p = cfg and cfg.pos
  return ns.ILVL_OFFSETS[p or ""] and p or "BOTTOMRIGHT"
end

-- The button's cooldown frame, if it has one (bags, character slots, other addons' item buttons).
local function CooldownOf(button)
  local cd = button.Cooldown or button.cooldown
  if not cd and button.GetName then
    local name = button:GetName()
    cd = name and _G[name .. "Cooldown"]
  end
  if type(cd) == "table" and cd.IsShown then return cd end
end

-- While a cooldown counts down (its numbers sit in the middle), a number placed in the middle row
-- moves to the bottom row of its column, so the two never overlap (Ben, Dec 2026).
local MIDDLE = { LEFT = "BOTTOMLEFT", CENTER = "BOTTOM", RIGHT = "BOTTOMRIGHT" }
local Text
local function WatchCooldown(button)
  local cd = CooldownOf(button)
  if not cd or button.__stCdHooked then return cd end
  button.__stCdHooked = true
  local function moved() if button.__stILvl and button.__stILvl:IsShown() then Text(button) end end
  cd:HookScript("OnShow", moved)
  cd:HookScript("OnHide", moved)
  return cd
end

function Text(button)
  local fs = button.__stILvl
  if not fs then
    fs = button:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    button.__stILvl = fs
  end
  local pos = ns.ILvlPos()
  local cd = WatchCooldown(button)
  if MIDDLE[pos] and cd and cd:IsShown() then pos = MIDDLE[pos] end
  if fs.__stPos ~= pos then
    fs.__stPos = pos
    local off = ns.ILVL_OFFSETS[pos]
    fs:ClearAllPoints()
    fs:SetPoint(pos, button, pos, off[1], off[2])
    fs:SetJustifyH(pos:find("LEFT") and "LEFT" or pos:find("RIGHT") and "RIGHT" or "CENTER")
  end
  return fs
end

local function Show(button, place, link)
  if not button then return end
  local level, quality
  if On(place) then level, quality = LevelOf(link) end
  if not level then
    if button.__stILvl then button.__stILvl:Hide() end
    return
  end
  overlays[button] = place
  local fs = Text(button)
  local r, g, b = 1, 1, 1
  if quality and QualityColor then
    local ok, qr, qg, qb = pcall(QualityColor, quality)
    if ok and qr then r, g, b = qr, qg, qb end
  end
  fs:SetTextColor(r, g, b)
  fs:SetText(floor(level + 0.5))
  fs:Show()
end

---------------------------------------------------------------------------
-- Character and inspect window
---------------------------------------------------------------------------
local function UpdateCharacter()
  for i = 1, #CHAR_SLOTS do
    local b = _G["Character" .. CHAR_SLOTS[i] .. "Slot"]
    if b then Show(b, "char", GetInventoryItemLink("player", b:GetID())) end
  end
end

local function InspectUnit()
  return InspectFrame and InspectFrame.unit
end

local function UpdateInspect()
  local unit = InspectUnit()
  for i = 1, #CHAR_SLOTS do
    local b = _G["Inspect" .. CHAR_SLOTS[i] .. "Slot"]
    if b then Show(b, "inspect", unit and GetInventoryItemLink(unit, b:GetID())) end
  end
end

---------------------------------------------------------------------------
-- Bags (the game's own bag windows)
---------------------------------------------------------------------------
local GetContainerItemLink = (C_Container and C_Container.GetContainerItemLink) or _G["GetContainerItemLink"]

local function BagButton(frame, b)
  if not b or b:IsForbidden() then return end
  local bag = b.GetBagID and b:GetBagID() or frame:GetID()
  local slot = b:GetID()
  Show(b, "bags", (bag and slot and b:IsShown()) and GetContainerItemLink(bag, slot) or nil)
end

local function UpdateBagFrame(frame)
  if not (frame and frame:IsShown()) then return end
  if frame.Items then
    for _, b in pairs(frame.Items) do BagButton(frame, b) end
    return
  end
  local name = frame:GetName()
  if not name then return end
  for i = 1, 36 do
    local b = _G[name .. "Item" .. i]
    if not b then break end
    BagButton(frame, b)
  end
end

local bagFrames = {}
local function BagFrames()
  if #bagFrames == 0 then
    for i = 1, (NUM_CONTAINER_FRAMES or 13) do
      local f = _G["ContainerFrame" .. i]
      if f then bagFrames[#bagFrames + 1] = f end
    end
    if ContainerFrameCombinedBags then bagFrames[#bagFrames + 1] = ContainerFrameCombinedBags end
  end
  return bagFrames
end

local function UpdateBags()
  local list = BagFrames()
  for i = 1, #list do UpdateBagFrame(list[i]) end
end

---------------------------------------------------------------------------
-- Baganator (optional, only when it is loaded): a corner widget through its public plugin API.
-- Baganator places widgets only in corners: the widget goes to the corner nearest to the chosen
-- point, the number itself is anchored on Baganator's button at the exact point.
---------------------------------------------------------------------------
local bagan = { on = false, widgets = setmetatable({}, { __mode = "k" }) } -- widget -> its button

local function NearestCorner(pos)
  local v = pos:find("TOP") and "top" or "bottom"
  local h = pos:find("LEFT") and "left" or "right"
  return v .. "_" .. h
end

local BaganText
function BaganText(widget, button)
  local fs = widget.text
  local pos = ns.ILvlPos()
  local cd = CooldownOf(button)
  if cd and not button.__stCdHooked then
    button.__stCdHooked = true
    local function moved() BaganText(widget, button) end
    cd:HookScript("OnShow", moved)
    cd:HookScript("OnHide", moved)
  end
  if MIDDLE[pos] and cd and cd:IsShown() then pos = MIDDLE[pos] end
  if fs.__stPos ~= pos then
    fs.__stPos = pos
    local off = ns.ILVL_OFFSETS[pos]
    fs:ClearAllPoints()
    fs:SetPoint(pos, button, pos, off[1], off[2])
    fs:SetJustifyH(pos:find("LEFT") and "LEFT" or pos:find("RIGHT") and "RIGHT" or "CENTER")
  end
end

-- true: show the widget, false: hide it, nil: the item is still loading (Baganator asks again,
-- and Later refreshes Baganator's buttons once the data is there)
local function BaganUpdate(widget, details)
  local button = bagan.widgets[widget]
  if not button or not On("bags") then return false end
  local link = type(details) == "table" and Pub(details.itemLink) or nil
  if type(link) ~= "string" then return false end
  local level, quality = LevelOf(link)
  if not level then
    if tries[link] and tries[link] <= MAX_TRIES then return nil end
    return false
  end
  BaganText(widget, button)
  local r, g, b = 1, 1, 1
  if quality and QualityColor then
    local ok, qr, qg, qb = pcall(QualityColor, quality)
    if ok and qr then r, g, b = qr, qg, qb end
  end
  widget.text:SetTextColor(r, g, b)
  widget.text:SetText(floor(level + 0.5))
  return true
end

local function BaganRefresh()
  local bag = Global("Baganator")
  local api = bag and bag.API
  if bagan.on and api and api.RequestItemButtonsRefresh then pcall(api.RequestItemButtonsRefresh) end
end

local function HookBaganator()
  local bag = Global("Baganator")
  local api = bag and bag.API
  if bagan.on or not (api and api.RegisterCornerWidget) then return end
  bagan.on = true
  pcall(api.RegisterCornerWidget, L["StatTrim: item level"], "stattrim_itemlevel", function(widget, details)
    local ok, r = pcall(BaganUpdate, widget, details)
    if ok then return r end
    return false
  end, function(button)
    local widget = CreateFrame("Frame", nil, button)
    widget:SetSize(18, 12)
    local fs = widget:CreateFontString(nil, "OVERLAY")
    fs:SetFont(STANDARD_TEXT_FONT, 12, "OUTLINE")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    widget.text = fs
    bagan.widgets[widget] = button
    BaganText(widget, button)
    return widget
  end, { corner = NearestCorner(ns.ILvlPos()), priority = 1 })
end

---------------------------------------------------------------------------
-- Merchant and loot
---------------------------------------------------------------------------
local function UpdateMerchant()
  if not (MerchantFrame and MerchantFrame:IsShown()) then return end
  local per = MERCHANT_ITEMS_PER_PAGE or 10
  local buyback = MerchantFrame.selectedTab == 2
  for i = 1, per do
    local b = _G["MerchantItem" .. i .. "ItemButton"]
    if b then
      local link
      if buyback then
        link = GetBuybackItemLink and GetBuybackItemLink(i)
      else
        local index = ((MerchantFrame.page or 1) - 1) * per + i
        link = GetMerchantItemLink(index)
      end
      Show(b, "merchant", b:IsVisible() and link or nil)
    end
  end
end

local function LootLink(slot)
  slot = Pub(slot)
  if not slot then return nil end
  return GetLootSlotLink(slot)
end

local function UpdateLoot()
  if not (LootFrame and LootFrame:IsShown()) then return end
  -- the classic loot window: LootButton1..n with .slot
  for i = 1, (LOOTFRAME_NUMBUTTONS or 4) do
    local b = _G["LootButton" .. i]
    if b then Show(b, "loot", b:IsShown() and LootLink(b.slot) or nil) end
  end
  -- the newer loot window: a ScrollBox of elements with an item button
  local box = LootFrame.ScrollBox
  if box and box.ForEachFrame then
    box:ForEachFrame(function(f)
      local slot = f.GetSlotIndex and f:GetSlotIndex() or f.slotIndex
      Show(f.Item or f, "loot", LootLink(slot))
    end)
  end
end

---------------------------------------------------------------------------
-- Average item level: the stat row
---------------------------------------------------------------------------
local function Average()
  if GetAverageItemLevel then
    local ok, _, equipped = pcall(GetAverageItemLevel)
    local avg = ok and Pub(equipped)
    if avg and avg > 0 then return avg end
  end
  local sum = 0
  for i = 1, #AVG_SLOTS do
    local slot = AVG_SLOTS[i]
    local level = LevelOf(GetInventoryItemLink("player", slot))
    if level then
      sum = sum + level
      -- a two-handed weapon with the off hand empty counts for both hands
      if slot == 16 and not GetInventoryItemLink("player", 17) then
        local link = GetInventoryItemLink("player", 16)
        local _, _, _, loc = GetInfoInstant(link or 0)
        if loc == "INVTYPE_2HWEAPON" then sum = sum + level end
      end
    end
  end
  return sum / #AVG_SLOTS
end

local row
local function RowText()
  if not (row and row:IsShown()) then return end
  row.value:SetText(format("%d", floor(Average() + 0.5)))
end

local function RowEnter(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
  GameTooltip:SetText(L[ROW_LABEL], 1, 1, 1)
  GameTooltip:AddLine(format(L["Average of your equipped gear: %.1f"], Average()), 1, 0.82, 0)
  GameTooltip:AddLine(L["Shirt and tabard do not count. A two-handed weapon counts for both hands."], 0.7, 0.7, 0.7, true)
  GameTooltip:Show()
end

-- the leftmost and rightmost visible text of a row of the game
local function RowTexts(f)
  local left, right, lx, rx
  for i = 1, select("#", f:GetRegions()) do
    local r = select(i, f:GetRegions())
    if r:GetObjectType() == "FontString" and r:IsShown() then
      local x = Pub(r:GetLeft())
      if x then
        if not lx or x < lx then left, lx = r, x end
        if not rx or x > rx then right, rx = r, x end
      end
    end
  end
  return left, right
end

local function CopyFont(dst, src, fallback)
  local ok = src and pcall(function()
    local obj = src:GetFontObject()
    if obj then dst:SetFontObject(obj) else dst:SetFont(src:GetFont()) end
    dst:SetTextColor(src:GetTextColor())
  end)
  if not ok then dst:SetFontObject(fallback) end
end

local function GetRow(container)
  if not row then
    row = CreateFrame("Frame", nil, container)
    row.__stILvl = true
    row.label = row:CreateFontString(nil, "ARTWORK", "GameFontNormalSmall")
    row.value = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.label:SetJustifyH("LEFT")
    row.value:SetJustifyH("RIGHT")
    row.label:SetText(L["Item Level"])
    row:EnableMouse(true)
    row:SetScript("OnEnter", RowEnter)
    row:SetScript("OnLeave", GameTooltip_Hide)
  elseif row:GetParent() ~= container then
    row:SetParent(container)
  end
  return row
end

-- Called by StatTrim's layout with the rows it collected (sorted, each with its category):
-- adds the item level row as the last stat of General (or of the first category).
function ns.ILvlInject(items, container)
  if not On("row") then
    if row then row:Hide() end
    return
  end
  local cat
  for i = 1, #items do
    local it = items[i]
    if not it.stat and it.label then
      if it.label:lower() == "general" then cat = it.label; break end
      cat = cat or it.label
    end
  end
  if not cat then return end
  local last, ref
  for i = 1, #items do
    local it = items[i]
    if it.cat == cat then
      last = i
      if it.stat then ref = it end
    end
  end
  ref = ref or items[last]
  local o = ref and ref.f.__stOrig
  if not o then return end
  local f = GetRow(container)
  local h = ref.h or o.h
  f:SetHeight(h)
  f.__stOrig = { pts = {}, off = items[last].off + 0.01, l = o.l, r = o.r, h = h, label = ROW_LABEL }
  f.__stSeen = true
  local left, right = RowTexts(ref.f)
  if ref.stat and not f.styled then
    f.styled = true
    CopyFont(f.label, left, "GameFontNormalSmall")
    CopyFont(f.value, right ~= left and right or nil, "GameFontHighlightSmall")
  end
  local fl, rl, rr = Pub(ref.f:GetLeft()), left and Pub(left:GetLeft()), right and Pub(right:GetRight())
  local fr = Pub(ref.f:GetRight())
  f.label:ClearAllPoints(); f.value:ClearAllPoints()
  f.label:SetPoint("LEFT", f, "LEFT", (fl and rl) and (rl - fl) or 8, 0)
  f.value:SetPoint("RIGHT", f, "RIGHT", (fr and rr and right ~= left) and (rr - fr) or -8, 0)
  f:Show()
  RowText()
  table.insert(items, last + 1, { f = f, stat = true, label = ROW_LABEL, off = f.__stOrig.off, h = h, cat = cat })
end

function ns.ILvlHideRow()
  if row then row:Hide(); row.__stSet = nil end
end

function ns.ILvlRowOn() return On("row") end

---------------------------------------------------------------------------
-- Settings (StatTrim's window adds the switches) and refresh
---------------------------------------------------------------------------
local function RefreshAll()
  UpdateCharacter()
  UpdateInspect()
  UpdateBags()
  UpdateMerchant()
  UpdateLoot()
  RowText()
  BaganRefresh()
  -- a place switched off: hide what it showed
  for b, place in next, overlays do
    if not On(place) and b.__stILvl then b.__stILvl:Hide() end
  end
end

ns.ILvlPlaces = {
  { "char", L["Character window"], L["Item level on each equipped slot of your character window."] },
  { "inspect", L["Inspect window"], L["Item level on the gear of the player you inspect."] },
  { "bags", L["Bags"], L["Item level on gear in your bags: the game's own bag windows and, when it is loaded, Baganator (its bags and bank; corner widget \"StatTrim: item level\" in Baganator's settings)."] },
  { "merchant", L["Merchant"], L["Item level on gear a merchant sells or buys back."] },
  { "loot", L["Loot"], L["Item level on gear in the loot window."] },
  { "row", L["Average row"], L["The average item level of your equipped gear as a row in the stats panel. Hide or move it like any other stat."] },
}

function ns.ILvlGet(place) return On(place) end

function ns.ILvlSetPos(p)
  cfg.pos = p
  for b in next, overlays do
    if b.__stILvl and b.__stILvl:IsShown() then Text(b) end
  end
  for w, b in next, bagan.widgets do BaganText(w, b) end
  BaganRefresh()
end

function ns.ILvlSet(place, v)
  cfg[place] = v and true or false
  RefreshAll()
  if place == "row" and ns.Apply then ns.Apply() end
end

local pending = {} -- fn -> true while one call waits
local function Soon(fn)
  if pending[fn] then return end
  pending[fn] = true
  C_Timer.After(0.1, function() pending[fn] = nil; fn() end)
end

-- one refresh of every place half a second after an item was missing its data; the items still
-- missing then ask for the next one, each at most MAX_TRIES times
local laterOn = false
Later = function()
  if laterOn then return end
  laterOn = true
  C_Timer.After(0.5, function() laterOn = false; RefreshAll() end)
end

local hookedInspect
local function HookInspect()
  if hookedInspect or not InspectFrame then return end
  hookedInspect = true
  if InspectPaperDollItemSlotButton_Update then
    hooksecurefunc("InspectPaperDollItemSlotButton_Update", function(b)
      local unit = InspectUnit()
      Show(b, "inspect", unit and GetInventoryItemLink(unit, b:GetID()))
    end)
  end
  InspectFrame:HookScript("OnShow", function() Soon(UpdateInspect) end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(self, event, arg)
  if event == "PLAYER_LOGIN" then
    StatTrimDB = StatTrimDB or {}
    StatTrimDB.itemLevels = StatTrimDB.itemLevels or {}
    cfg = StatTrimDB.itemLevels
    self:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    self:RegisterEvent("GET_ITEM_INFO_RECEIVED")
    self:RegisterEvent("BAG_UPDATE_DELAYED")
    self:RegisterEvent("INSPECT_READY")
    self:RegisterEvent("MERCHANT_SHOW")
    self:RegisterEvent("MERCHANT_UPDATE")
    self:RegisterEvent("LOOT_OPENED")
    self:RegisterEvent("ADDON_LOADED")
    if PaperDollItemSlotButton_Update then
      hooksecurefunc("PaperDollItemSlotButton_Update", function(b)
        if b and b.GetID and b:GetName() and b:GetName():match("^Character") then
          Show(b, "char", GetInventoryItemLink("player", b:GetID()))
        end
      end)
    end
    if CharacterFrame then CharacterFrame:HookScript("OnShow", function() Soon(UpdateCharacter) end) end
    if ContainerFrame_Update then hooksecurefunc("ContainerFrame_Update", UpdateBagFrame) end
    local list = BagFrames()
    for i = 1, #list do list[i]:HookScript("OnShow", function(f) C_Timer.After(0, function() UpdateBagFrame(f) end) end) end
    if MerchantFrame_UpdateMerchantInfo then hooksecurefunc("MerchantFrame_UpdateMerchantInfo", UpdateMerchant) end
    if MerchantFrame_UpdateBuybackInfo then hooksecurefunc("MerchantFrame_UpdateBuybackInfo", UpdateMerchant) end
    if LootFrame_Update then hooksecurefunc("LootFrame_Update", UpdateLoot) end
    if LootFrame and LootFrame.ScrollBox and LootFrame.ScrollBox.Update then
      hooksecurefunc(LootFrame.ScrollBox, "Update", UpdateLoot)
    end
    -- the newer container frames fill their buttons in UpdateItems, not ContainerFrame_Update
    for i = 1, #list do
      if list[i].UpdateItems then hooksecurefunc(list[i], "UpdateItems", UpdateBagFrame) end
    end
    HookInspect()
    pcall(HookBaganator) -- every addon is loaded at PLAYER_LOGIN
    UpdateCharacter()
  elseif event == "ADDON_LOADED" then
    if arg == "Blizzard_InspectUI" then HookInspect() end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    UpdateCharacter()
    RowText()
  elseif event == "GET_ITEM_INFO_RECEIVED" then
    if arg and wantID[arg] then
      wantID[arg] = nil
      Soon(RefreshAll)
    end
  elseif event == "BAG_UPDATE_DELAYED" then
    if On("bags") then UpdateBags() end
  elseif event == "INSPECT_READY" then
    C_Timer.After(0.1, UpdateInspect)
  elseif event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then
    Soon(UpdateMerchant)
  elseif event == "LOOT_OPENED" then
    C_Timer.After(0, UpdateLoot)
  end
end)
