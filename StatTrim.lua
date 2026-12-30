-- StatTrim: hide and reorder categories and stats in the character window (WoW: Forever).
-- Edit mode (gear icon above the stats panel): checkboxes and arrows on every row.
-- Normal mode: unchecked rows are removed, the rest move up.

local ADDON, ns = ...
local ipairs, next, type, tostring, select, unpack, pcall, wipe = ipairs, next, type, tostring, select, unpack, pcall, wipe
local abs, max, min, floor = math.abs, math.max, math.min, math.floor
local tsort, tinsert, tremove = table.sort, tinsert, tremove
local format = string.format
local L = ns.L
local function Say(...) print("|cff66ccffStatTrim|r", ...) end
local accDB, db, prof, container, opt, editBtn, LDBIcon -- prof: the active profile (hidden, order)
local editMode = false
local discover = false -- nothing read yet: lay out until the window closes, so the list window fills
local RefreshOptions, ToggleOptions
local EMPTY = {}

-- Non-stats tab frames inside CharacterFrame that must never be mistaken for the stats panel.
local OTHER_TABS = { "ReputationFrame", "TokenFrame", "SkillFrame", "HonorFrame", "PetPaperDollFrame", "CurrencyFrame" }

local function IsOtherTabFrame(f)
  for i = 1, #OTHER_TABS do
    local t = _G[OTHER_TABS[i]]
    if t and f == t then return true end
  end
  return false
end

local function IsOtherTabOpen()
  for i = 1, #OTHER_TABS do
    local t = _G[OTHER_TABS[i]]
    if t and t.IsVisible and t:IsVisible() then return true end
  end
  return false
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------
local function Clean(t)
  if t == nil then return nil end
  if issecretvalue and issecretvalue(t) then return nil end
  t = tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  t = t:gsub("^%s+", ""):gsub("[%s:]+$", "")
  if t == "" then return nil end
  return t
end

-- A number StatTrim may compare or calculate with: nil for a secret value. WoW Forever hides
-- frame positions and sizes as secret numbers in some states; comparing one is a Lua error.
local function Pub(v)
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v
end

local function RowInfoRegions(c, ...)
  local n, label, lx = 0, nil, nil
  for i = 1, select("#", ...) do
    local r = select(i, ...)
    if r:GetObjectType() == "FontString" and r:IsShown() then
      n = n + 1
      local ok, t = pcall(Clean, r:GetText())
      if ok and t then
        local x = Pub(r:GetLeft()) or 0
        if not label or (lx and x < lx) then label, lx = t, x end
      end
    end
  end
  if not label then return nil end
  return (c.Value ~= nil) or n >= 2, label
end

-- isStat, label of a row (nil if no readable text)
local function RowInfo(c)
  return RowInfoRegions(c, c:GetRegions())
end

local function CountRowChildren(...)
  local n = 0
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() and c:IsVisible() and RowInfo(c) then n = n + 1 end
  end
  return n
end

local function WalkChildren(depth, cb, ...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() and not IsOtherTabFrame(c) then
      cb(c)
      if depth > 0 then WalkChildren(depth - 1, cb, c:GetChildren()) end
    end
  end
end

local function FindContainer()
  if not (CharacterFrame and CharacterFrame:IsVisible()) then return nil end
  if IsOtherTabOpen() then return nil end
  local best, bestN, bestHasDP = nil, 0, false
  WalkChildren(10, function(f)
    if not f:IsVisible() then return end
    local n = CountRowChildren(f:GetChildren())
    if n >= 5 then
      local p = f:GetParent()
      local hasDP = (p and p.GetDataProvider ~= nil) and true or false
      if (hasDP and not bestHasDP) or (hasDP == bestHasDP and n > bestN) then
        best, bestN, bestHasDP = f, n, hasDP
      end
    end
  end, CharacterFrame)
  return best
end

local function Key(cat, stat) return stat and (cat .. "::" .. stat) or cat end

---------------------------------------------------------------------------
-- Positions (legacy path): remember original, restack, restore
---------------------------------------------------------------------------
local function Capture(c, label)
  local ct, cl, cr = Pub(container:GetTop()), Pub(container:GetLeft()), Pub(container:GetRight())
  local t, l, r = Pub(c:GetTop()), Pub(c:GetLeft()), Pub(c:GetRight())
  local h = Pub(c:GetHeight())
  if not (ct and cl and cr and t and l and r and h) then return false end
  local pts = {}
  for i = 1, c:GetNumPoints() do pts[i] = { c:GetPoint(i) } end
  c.__stOrig = { pts = pts, off = ct - t, l = l - cl, r = r - cr, h = h, label = label }
  return true
end

local function IsOurs(c)
  local s = c.__stSet
  if not s or c:GetNumPoints() ~= 2 then return false end
  local pt, rel, _, x, y = c:GetPoint(1)
  x, y = Pub(x), Pub(y)
  return pt == "TOPLEFT" and rel == container
    and abs((x or 0) - s.x) < 0.01 and abs((y or 0) - s.y) < 0.01
end

local function Restore(c)
  if not c.__stSet then return end
  c:ClearAllPoints()
  for _, p in ipairs(c.__stOrig.pts) do c:SetPoint(unpack(p, 1, 5)) end
  c.__stSet = nil
end

local function Place(c, off)
  local o = c.__stOrig
  c:ClearAllPoints()
  c:SetPoint("TOPLEFT", container, "TOPLEFT", o.l, -off)
  c:SetPoint("TOPRIGHT", container, "TOPRIGHT", o.r, -off)
  local s = c.__stSet
  if s then
    s.x, s.y = o.l, -off
  else
    c.__stSet = { x = o.l, y = -off }
  end
end

-- mode: "show" | "dim" | "hide"
local function SetVisual(c, mode)
  if c.__stMouse == nil then c.__stMouse = c:IsMouseEnabled() end
  if mode == "hide" then
    c:SetAlpha(0)
    if c.__stMouse then c:EnableMouse(false) end
  else
    c:SetAlpha(mode == "dim" and 0.35 or 1)
    if c.__stMouse then c:EnableMouse(true) end
  end
end

---------------------------------------------------------------------------
-- Checkboxes on the rows
---------------------------------------------------------------------------
local Apply

-- every checkbox (rows in edit mode, list window) ends here: hide or show a key, lay out again
-- A stat is hidden when its own box says so; otherwise, after a role template, when the
-- template does not list it (prof.show: visible names, lower case). false = shown on purpose.
local function StatHidden(cat, label)
  local v = prof.hidden[Key(cat, label)]
  if v ~= nil then return v end
  return prof.show ~= nil and not prof.show[label:lower()]
end

local function SetHidden(key, hidden)
  if hidden then prof.hidden[key] = true
  elseif prof.show then prof.hidden[key] = false
  else prof.hidden[key] = nil end
  Apply()
  if opt and opt:IsShown() then RefreshOptions() end
end

local function RowCheckClick(self) SetHidden(self.key, not self:GetChecked()) end

-- a game-style checkbox on a row of the stats panel
local function RowCheck(c, point, x)
  local cb = CreateFrame("CheckButton", nil, c, "UICheckButtonTemplate")
  cb:SetSize(18, 18)
  cb:SetPoint(point, c, point, x, 0)
  cb:SetFrameLevel(c:GetFrameLevel() + 10)
  if cb.SetIgnoreParentAlpha then cb:SetIgnoreParentAlpha(true) end
  cb:SetScript("OnClick", RowCheckClick)
  return cb
end

---------------------------------------------------------------------------
-- Scan + apply
---------------------------------------------------------------------------
local knownSets = {}
local function Remember(items)
  local changed, k = false, db.known
  for i = 1, #items do
    local it = items[i]
    if it.cat then
      if not k.stats[it.cat] then
        k.stats[it.cat] = {}; tinsert(k.cats, it.cat); changed = true
      end
      if it.stat then
        local set = knownSets[it.cat]
        if not set then
          set = {}
          for _, s in ipairs(k.stats[it.cat]) do set[s] = true end
          knownSets[it.cat] = set
        end
        if not set[it.label] then
          set[it.label] = true
          tinsert(k.stats[it.cat], it.label)
          changed = true
        end
      end
    end
  end
  return changed
end

local tall -- forward declaration for editBtn combat guard

local function ToggleEditMode()
  if not editMode and not tall and InCombatLockdown() then
    Say(L["Edit mode can only be entered out of combat."])
    return false
  end
  editMode = not editMode
  Apply()
  return true
end

local function UpdateEditButton()
  if not container then return end
  local anchor = container:GetParent() or container
  if not editBtn then
    editBtn = CreateFrame("Button", nil, anchor:GetParent() or CharacterFrame)
    editBtn:SetSize(20, 20)
    editBtn:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
    editBtn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    editBtn:SetFrameLevel(anchor:GetFrameLevel() + 20)
    editBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    editBtn:SetScript("OnClick", function(self, button)
      if button == "RightButton" then ToggleOptions() return end
      ToggleEditMode()
      -- the tooltip under the mouse names the click's new meaning at once
      if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    editBtn:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText("StatTrim")
      GameTooltip:AddLine(editMode and L["Click: finish editing"] or L["Click: show/hide and reorder stats"], 1, 1, 1)
      GameTooltip:AddLine(L["Right-click: list window, default order, report a bug"], 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end)
    editBtn:SetScript("OnLeave", GameTooltip_Hide)
  end
  editBtn:ClearAllPoints()
  editBtn:SetPoint("BOTTOMRIGHT", anchor, "TOPRIGHT", -2, 4)
  editBtn:Show()
  if editMode then editBtn:LockHighlight() else editBtn:UnlockHighlight() end
end

---------------------------------------------------------------------------
-- ScrollBox path (taint-safe): never touch Blizzard's data provider.
-- The ScrollBox is made tall once (out of combat) so every row frame exists,
-- then rows are only repositioned / faded. Scrolling is handled by StatTrim.
---------------------------------------------------------------------------
local sb, sbOrig, viewH
local scroll, maxScroll = 0, 0
local relayouting = false
local pendingRelayout = false
local curCats, curStats = {}, {} -- current order (for arrows)
local lastFinal = {}             -- cached ordered rows for lightweight wheel scrolling
local TALL_HEIGHT = 2000
local WHEEL_STEP = 46

local Relayout

local function Active()
  if editMode or discover then return true end
  if next(prof.hidden) or prof.show then return true end
  if prof.order.cats or next(prof.order.stats) then return true end
  -- the item level row (#33) needs StatTrim's layout to sit among the game's rows
  if ns.ILvlRowOn and ns.ILvlRowOn() then return true end
  return false
end

-- Everything anchored to the ScrollBox (scrollbar, its own textures) is moved to a
-- proxy frame with the original rect, so nothing stretches with the tall ScrollBox.
local proxy
local moved = {}

local function Reanchor(obj, isOwnRegion)
  local n = obj:GetNumPoints()
  if n == 0 then return end
  local pts, hit = {}, false
  for i = 1, n do
    local p = { obj:GetPoint(i) }
    pts[i] = p
    if p[2] == sb or (isOwnRegion and p[2] == nil) then hit = true end
  end
  if not hit then return end
  moved[#moved + 1] = { obj = obj, pts = pts }
  obj:ClearAllPoints()
  for _, p in ipairs(pts) do
    local rel = p[2]
    if rel == sb or (isOwnRegion and rel == nil) then rel = proxy end
    obj:SetPoint(p[1], rel, p[3], p[4], p[5])
  end
end

local function ReanchorChildren(...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if c ~= sb and c ~= proxy and c ~= editBtn and not c:IsForbidden() then Reanchor(c, false) end
  end
end

local function ReanchorRegions(...)
  for i = 1, select("#", ...) do
    Reanchor(select(i, ...), true)
  end
end

local function MakeTall()
  if tall then return true end
  if InCombatLockdown() then
    pendingRelayout = true
    return false
  end
  local parent = sb:GetParent()
  local l, t, pl, pt = Pub(sb:GetLeft()), Pub(sb:GetTop()), Pub(parent:GetLeft()), Pub(parent:GetTop())
  local h, w = Pub(sb:GetHeight()), Pub(sb:GetWidth())
  if not (l and t and pl and pt and h and w) then return false end
  local pts = {}
  for i = 1, sb:GetNumPoints() do pts[i] = { sb:GetPoint(i) } end
  viewH = h
  sbOrig = { pts = pts, w = w, hit = { sb:GetHitRectInsets() } }

  proxy = proxy or CreateFrame("Frame", nil, parent)
  proxy:ClearAllPoints()
  for _, p in ipairs(pts) do proxy:SetPoint(unpack(p, 1, 5)) end
  if #pts < 2 then proxy:SetSize(sbOrig.w, viewH) end

  wipe(moved)
  ReanchorChildren(parent:GetChildren())
  ReanchorRegions(sb:GetRegions())

  sb:ClearAllPoints()
  sb:SetPoint("TOPLEFT", parent, "TOPLEFT", l - pl, t - pt)
  sb:SetSize(sbOrig.w, TALL_HEIGHT)
  -- Only the original area reacts to the mouse
  sb:SetHitRectInsets(0, 0, 0, TALL_HEIGHT - viewH)
  tall = true
  scroll = 0
  return true
end

local function RestoreSB()
  if not tall or InCombatLockdown() then return end
  sb:ClearAllPoints()
  for _, p in ipairs(sbOrig.pts) do sb:SetPoint(unpack(p, 1, 5)) end
  sb:SetHeight(viewH)
  sb:SetHitRectInsets(unpack(sbOrig.hit))
  for i = #moved, 1, -1 do
    local m = moved[i]
    m.obj:ClearAllPoints()
    for _, p in ipairs(m.pts) do m.obj:SetPoint(unpack(p, 1, 5)) end
  end
  wipe(moved)
  tall = false
end

local function Move(kind, cat, label, dir)
  local src = (kind == "cat") and curCats or curStats[cat]
  if not src then return end
  local list = {}
  for i, v in ipairs(src) do list[i] = v end
  local want = (kind == "cat") and cat or label
  for i, v in ipairs(list) do
    if v == want then
      local j = i + dir
      if j >= 1 and j <= #list then list[i], list[j] = list[j], list[i] end
      break
    end
  end
  if kind == "cat" then prof.order.cats = list else prof.order.stats[cat] = list end
  Apply()
end

local function TipOnEnter(self)
  GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.__stTip, 1, 1, 1); GameTooltip:Show()
end

-- scripts are set once per frame; later calls only change the text
local function SetTip(f, text)
  f.__stTip = text
  if f.__stTipSet then return end
  f.__stTipSet = true
  f:SetScript("OnEnter", TipOnEnter)
  f:SetScript("OnLeave", GameTooltip_Hide)
end

local function MakeArrow(parent, up)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(16, 16)
  b:SetNormalTexture(up and "Interface\\Buttons\\Arrow-Up-Up" or "Interface\\Buttons\\Arrow-Down-Up")
  b:SetPushedTexture(up and "Interface\\Buttons\\Arrow-Up-Down" or "Interface\\Buttons\\Arrow-Down-Down")
  b:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  b:SetFrameLevel(parent:GetFrameLevel() + 10)
  if b.SetIgnoreParentAlpha then b:SetIgnoreParentAlpha(true) end
  b:SetScript("OnClick", function(self) Move(self.kind, self.cat, self.label, up and -1 or 1) end)
  SetTip(b, up and L["Move up"] or L["Move down"])
  return b
end

local function Controls(c)
  local t = c.__stCtl
  if t then return t end
  t = { cb = RowCheck(c, "LEFT", -6), name = RowCheck(c, "RIGHT", -38) }
  SetTip(t.name, L["Show category name (stats stay visible)"])
  t.up = MakeArrow(c, true);  t.up:SetPoint("RIGHT", c, "RIGHT", -20, 0)
  t.down = MakeArrow(c, false); t.down:SetPoint("RIGHT", c, "RIGHT", -4, 0)
  c.__stCtl = t
  return t
end

-- Edit mode text layout: shift the label right of the checkbox, hide the value
-- so the arrows don't cover it. Restored when edit mode ends.
local LABEL_SHIFT = 14
-- A category title sits between the show checkbox (left) and the name checkbox and arrows (right).
local HEAD_LEFT, HEAD_RIGHT = 14, 58
-- right edge of a stat label in edit mode: left of the arrows
local STAT_RIGHT = 38

-- points: also put a shifted label back (false when Blizzard already reset it)
local function RestoreTextRegions(points, ...)
  for i = 1, select("#", ...) do
    local r = select(i, ...)
    if r.__stEdit then
      if points and r.__stPts then
        r:ClearAllPoints()
        for _, p in ipairs(r.__stPts) do r:SetPoint(unpack(p, 1, 5)) end
      end
      if r.__stAlpha then r:SetAlpha(r.__stAlpha) end
      if r.__stFont then r:SetFont(unpack(r.__stFont, 1, 3)) end
      r.__stEdit, r.__stPts, r.__stX, r.__stAlpha, r.__stFont = nil, nil, nil, nil, nil
    end
  end
end

local function RestoreText(c)
  if not c.__stTextEdited then return end
  c.__stTextEdited = nil
  RestoreTextRegions(true, c:GetRegions())
end

-- false if Blizzard reset a moved label's points or a faded text's alpha
local function TextIntactRegions(...)
  for i = 1, select("#", ...) do
    local r = select(i, ...)
    if r.__stEdit and r:GetObjectType() == "FontString" then
      if r.__stX then
        local _, _, _, x = r:GetPoint(1)
        x = Pub(x)
        if not x or abs(x - r.__stX) > 0.01 then return false end
      elseif r.__stAlpha and (Pub(r:GetAlpha()) or 0) > 0 then
        return false
      end
    end
  end
  return true
end


local editFS = {}
local function CollectVisibleFS(...)
  wipe(editFS)
  local label, lx = nil, nil
  for i = 1, select("#", ...) do
    local r = select(i, ...)
    if r:GetObjectType() == "FontString" and r:IsShown() then
      editFS[#editFS + 1] = r
      local x = Pub(r:GetLeft())
      if not label or (x and (not lx or x < lx)) then label, lx = r, x end
    end
  end
  return label
end

-- Texts are never cut: one wider than its room in edit mode gets a smaller font size (kept
-- colour and outline), put back with the rest when edit mode ends.
local function FitText(r, room)
  local w = Pub(r.GetUnboundedStringWidth and r:GetUnboundedStringWidth() or r:GetStringWidth())
  if not (room and w) or room <= 0 or w <= room then return end
  local font, size, flags = r:GetFont()
  size = Pub(size)
  if not (font and size) then return end
  r.__stEdit = true
  r.__stFont = r.__stFont or { font, size, flags }
  r:SetFont(font, max(8, math.floor(size * room / w)), flags)
end

-- A category title between the checkboxes: own points, smaller if it does not fit.
local function EditHead(c, r)
  local pts = {}
  for j = 1, r:GetNumPoints() do pts[j] = { r:GetPoint(j) } end
  r.__stEdit, r.__stPts, r.__stX = true, pts, HEAD_LEFT
  r:ClearAllPoints()
  r:SetPoint("LEFT", c, "LEFT", HEAD_LEFT, 0)
  r:SetPoint("RIGHT", c, "RIGHT", -HEAD_RIGHT, 0)
  local w = Pub(c:GetWidth())
  FitText(r, w and (w - HEAD_LEFT - HEAD_RIGHT))
end

local function EditText(c, isStat)
  if c.__stTextEdited and not TextIntactRegions(c:GetRegions()) then
    -- Blizzard put the label back itself: drop the stale state, keep its points
    RestoreTextRegions(false, c:GetRegions())
    c.__stTextEdited = nil
  end
  if c.__stTextEdited == (isStat and "stat" or "head") then return end
  RestoreText(c)
  local label = CollectVisibleFS(c:GetRegions())
  if not isStat then
    if label then EditHead(c, label) end
    c.__stTextEdited = "head"
    return
  end
  for i = 1, #editFS do
    local r = editFS[i]
    if r == label then
      local pts, secret = {}, false
      for j = 1, r:GetNumPoints() do
        local p = { r:GetPoint(j) }
        pts[j] = p
        if issecretvalue and (issecretvalue(p[4]) or issecretvalue(p[5])) then secret = true end
      end
      -- a hidden (secret) offset cannot be added to: the label then stays where it is
      if not secret then
        local left, right = Pub(r:GetLeft()), Pub(c:GetRight())
        r.__stEdit = true
        r.__stPts = pts
        r.__stX = (pts[1] and pts[1][4] or 0) + LABEL_SHIFT
        r:ClearAllPoints()
        for _, p in ipairs(pts) do
          r:SetPoint(p[1], p[2], p[3], (p[4] or 0) + LABEL_SHIFT, p[5] or 0)
        end
        if left and right then FitText(r, right - STAT_RIGHT - (left + LABEL_SHIFT)) end
      end
    else
      r.__stEdit = true
      r.__stAlpha = Pub(r:GetAlpha()) or 1
      r:SetAlpha(0)
    end
  end
  c.__stTextEdited = "stat"
end

local function HideControls(c)
  local t = c.__stCtl
  if t then t.cb:Hide(); t.name:Hide(); t.up:Hide(); t.down:Hide() end
  RestoreText(c)
end

-- Hoisted sort helpers + O(1) rank maps
local function SortByOff(a, b) return a.off < b.off end

local sortCatRank, sortCatPos
local function SortCats(a, b)
  local ra = (sortCatRank and sortCatRank[a]) or (1000 + sortCatPos[a])
  local rb = (sortCatRank and sortCatRank[b]) or (1000 + sortCatPos[b])
  if ra ~= rb then return ra < rb end
  return sortCatPos[a] < sortCatPos[b]
end

local sortStatRank
local function SortStats(a, b)
  local ra = (sortStatRank and (sortStatRank[a.okey] or (a.okey ~= a.label and sortStatRank[a.label]))) or (1000 + a.pos)
  local rb = (sortStatRank and (sortStatRank[b.okey] or (b.okey ~= b.label and sortStatRank[b.label]))) or (1000 + b.pos)
  if ra ~= rb then return ra < rb end
  return a.pos < b.pos
end

local rankMapScratch = {}
local function BuildRankMap(list)
  if not list then return nil end
  wipe(rankMapScratch)
  for i = 1, #list do
    if rankMapScratch[list[i]] == nil then rankMapScratch[list[i]] = i end
  end
  return rankMapScratch
end

local touched = false -- rows were moved, faded or got controls since the last RestoreAll

local function RestoreChildren(...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() then
      Restore(c)
      HideControls(c)
      SetVisual(c, "show")
    end
  end
end

local function HideChildrenControls(...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() then HideControls(c) end
  end
end

local function RestoreAll()
  if not (touched or tall) then return end
  touched = false
  wipe(lastFinal)
  if container then RestoreChildren(container:GetChildren()) end
  if ns.ILvlHideRow then ns.ILvlHideRow() end
  RestoreSB()
end

-- Reposition and apply visibility/controls for the ordered `lastFinal` rows.
-- Used both at the end of DoRelayout() and directly on mouse-wheel scrolling.
local function PositionRows()
  local cursor = 0
  for i = 1, #lastFinal do
    local it = lastFinal[i]
    local c = it.f
    if not editMode and it.hide then
      HideControls(c)
      SetVisual(c, "hide")
    else
      local y = cursor - scroll
      Place(c, y)
      cursor = cursor + it.h
      local inside = y > -0.5 and (y + it.h) <= (viewH or 0) + 0.5
      if not inside then
        HideControls(c)
        SetVisual(c, "hide")
      elseif editMode and it.cat then
        local t = Controls(c)
        local catOff = prof.hidden[it.cat]
        if it.stat then
          t.cb.key = Key(it.cat, it.label)
          t.cb:SetChecked(not StatHidden(it.cat, it.label))
          if catOff then t.cb:Disable() else t.cb:Enable() end
          t.name:Hide()
          t.up.kind, t.down.kind = "stat", "stat"
        else
          t.cb.key = it.cat
          t.cb:SetChecked(not catOff); t.cb:Enable()
          t.name.key = it.cat .. "##name"
          t.name:SetChecked(not prof.hidden[t.name.key]); t.name:Show()
          t.up.kind, t.down.kind = "cat", "cat"
        end
        SetTip(t.cb, it.stat and L["Show stat"] or L["Show whole category"])
        local mc = it.stat and (it.host or it.cat) or it.cat
        local ml = it.stat and it.okey or it.label
        t.up.cat, t.up.label, t.down.cat, t.down.label = mc, ml, mc, ml
        t.cb:Show(); t.up:Show(); t.down:Show()
        EditText(c, it.stat)
        SetVisual(c, it.hide and "dim" or "show")
      else
        HideControls(c)
        SetVisual(c, "show")
      end
    end
  end
end

local function CollectRows(items, ...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() and c:IsShown() and not c.__stILvl then
      c.__stSeen = true
      local isStat, label = RowInfo(c)
      if label then
        -- The saved place is the game's only while the row is ours and still shows the same stat.
        -- A row we never placed (hidden from the start) is where the game put it: read it again,
        -- the ScrollBox reuses rows for other stats (#27: stats landed in the wrong category).
        if not (c.__stSet and IsOurs(c) and c.__stOrig and c.__stOrig.label == label) then
          c.__stSet = nil; c.__stOrig = nil
        end
        if c.__stOrig or Capture(c, label) then
          -- Always read current height so ScrollBox recycling of row #1 never uses a stale height.
          local h = Pub(c:GetHeight()) or 0
          items[#items + 1] = { f = c, stat = isStat, label = label, off = c.__stOrig.off, h = h > 0 and h or c.__stOrig.h }
        end
      end
    end
  end
end

local function DoRelayout()
  if not Active() then
    pendingRelayout = false
    RestoreAll()
    return
  end
  if not MakeTall() then return end
  pendingRelayout = false
  touched = true
  wipe(lastFinal)

  -- Collect rows; recapture positions Blizzard has (re)set
  local items = {}
  CollectRows(items, container:GetChildren())
  tsort(items, SortByOff)

  local cat
  for i = 1, #items do
    local it = items[i]
    if not it.stat then cat = it.label end
    it.cat = cat
  end
  if ns.ILvlInject then ns.ILvlInject(items, container) end
  if Remember(items) and opt and opt:IsShown() then RefreshOptions() end

  -- Blocks per category
  local pre, blocks, cats = {}, {}, {}
  for i = 1, #items do
    local it = items[i]
    if not it.cat then
      pre[#pre + 1] = it
    elseif not it.stat then
      if not blocks[it.cat] then cats[#cats + 1] = it.cat end
      blocks[it.cat] = { header = it, stats = {} }
    elseif blocks[it.cat] then
      tinsert(blocks[it.cat].stats, it)
    end
  end

  -- Category order
  local catPos = {}
  for i = 1, #cats do catPos[cats[i]] = i end
  sortCatRank = BuildRankMap(prof.order.cats)
  sortCatPos = catPos
  tsort(cats, SortCats)
  curCats = cats

  -- Groups: a category whose name is hidden merges its stats into the group above
  local groups = {}
  for i = 1, #cats do
    local c = cats[i]
    local b = blocks[c]
    if prof.hidden[c .. "##name"] and #groups > 0 then
      local g = groups[#groups]
      for j = 1, #b.stats do g.stats[#g.stats + 1] = b.stats[j] end
      g.extra[#g.extra + 1] = b.header
    else
      groups[#groups + 1] = { cat = c, header = b.header, stats = b.stats, extra = {} }
    end
  end

  -- Stat order within each group
  curStats = {}
  for gi = 1, #groups do
    local g = groups[gi]
    local order = prof.order.stats[g.cat]
    -- merged stats are keyed with their own category, so equal labels stay apart
    for p = 1, #g.stats do
      local it = g.stats[p]
      it.pos = p; it.host = g.cat
      it.okey = (it.cat == g.cat) and it.label or Key(it.cat, it.label)
    end
    sortStatRank = BuildRankMap(order)
    tsort(g.stats, SortStats)
    local labels = {}
    for p = 1, #g.stats do labels[p] = g.stats[p].okey end
    curStats[g.cat] = labels
  end

  -- Visibility
  for gi = 1, #groups do
    local g = groups[gi]
    local allOff = #g.stats > 0
    for p = 1, #g.stats do
      local it = g.stats[p]
      it.hide = prof.hidden[it.cat] or StatHidden(it.cat, it.label)
      if not it.hide then allOff = false end
    end
    g.header.hide = prof.hidden[g.cat] or prof.hidden[g.cat .. "##name"] or allOff
    for p = 1, #g.extra do g.extra[p].hide = true end
  end

  for i = 1, #pre do lastFinal[#lastFinal + 1] = pre[i] end
  for gi = 1, #groups do
    local g = groups[gi]
    lastFinal[#lastFinal + 1] = g.header
    for p = 1, #g.stats do lastFinal[#lastFinal + 1] = g.stats[p] end
    for p = 1, #g.extra do lastFinal[#lastFinal + 1] = g.extra[p] end
  end

  -- Total height of shown rows -> scroll range
  local total = 0
  for i = 1, #lastFinal do
    local it = lastFinal[i]
    if editMode or not it.hide then total = total + it.h end
  end
  maxScroll = max(0, total - (viewH or total))
  if scroll > maxScroll then scroll = maxScroll end
  if scroll < 0 then scroll = 0 end

  PositionRows()
end

-- An error must not leave the guard set: StatTrim would stop working until a /reload.
function Relayout()
  if relayouting or not (container and sb) then return end
  relayouting = true
  local ok, err = pcall(DoRelayout)
  relayouting = false
  if not ok then geterrorhandler()(err) end
end

-- Has Blizzard changed the panel since the last layout? New rows, or rows it moved back.
local function StaleChildren(...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() and c:IsShown() and not c.__stILvl then
      if not c.__stSeen then return true end
      if c.__stSet and not IsOurs(c) then return true end
    end
  end
  return false
end


local hookedSB
local function HookSB()
  if hookedSB == sb then return end
  hookedSB = sb
  -- Runs after Blizzard's own (secure) update; we only move/fade frames.
  if sb.Update then hooksecurefunc(sb, "Update", function() Relayout() end) end
  sb:HookScript("OnMouseWheel", function(_, delta)
    if not tall then return end
    local nextScroll = min(maxScroll, max(0, scroll - delta * WHEEL_STEP))
    if nextScroll == scroll then return end
    scroll = nextScroll
    if #lastFinal > 0 and not StaleChildren(container:GetChildren()) then
      relayouting = true
      local ok, err = pcall(PositionRows)
      relayouting = false
      if not ok then geterrorhandler()(err) end
    else
      Relayout()
    end
  end)
end

local warned
-- fromPoll: the 0.1 s poll while the character window is open; it only lays out again
-- when Blizzard changed the panel. Every other caller (clicks, settings) always does.
function Apply(fromPoll)
  if not (CharacterFrame and CharacterFrame:IsVisible()) then return end
  if container and not container:IsVisible() then
    if editBtn then editBtn:Hide() end
    return
  end
  if fromPoll then
    if InCombatLockdown() and not tall then
      if Active() then pendingRelayout = true end
      return
    end
    if container and container:IsVisible() and sb == container:GetParent() then
      if editBtn and not editBtn:IsShown() then editBtn:Show() end
      if not ((tall or Active()) and StaleChildren(container:GetChildren())) then return end
    end
  end
  if not container then
    container = FindContainer()
  end
  if not (container and container:IsVisible()) then return end
  local parent = container:GetParent()
  if not (parent and parent.GetDataProvider) then
    if not warned then
      warned = true
      Say(L["Unsupported stats panel layout."])
    end
    return
  end
  sb = parent
  UpdateEditButton()
  HookSB()
  Relayout()
end

---------------------------------------------------------------------------
-- Profiles (#27): hidden stats and order live account-wide in StatTrimDB.profiles, so another
-- character's setup can be copied. A character uses "Name - Realm"; with one profile per spec on,
-- "Name - Realm: Tree". The rows seen (db.known) stay per character.
---------------------------------------------------------------------------
local charKey, profKey
-- On Forever GetRealmName() is empty: "Name - " and "Name - : Tree" show as "Name" and "Name: Tree".
local function Shown(key) return (key:gsub(" %- :", ":"):gsub(" %- $", "")) end

-- a fresh profile, or a copy of src (a profile, or the per-character tables before profiles)
local function NewProfile(src)
  local p = { hidden = {}, order = { stats = {} } }
  if src and type(src.hidden) == "table" then p.hidden = CopyTable(src.hidden) end
  if src and type(src.show) == "table" then p.show = CopyTable(src.show) end
  if src and type(src.order) == "table" then
    p.order = CopyTable(src.order)
    p.order.stats = p.order.stats or {}
  end
  return p
end

-- WoW Forever's talents are the trait system; GetTalentTabInfo has nothing there. The talent trees are
-- the node groups with a display name; their order is the one on screen, left to right.
-- Returns { { name, points, x }, ... } or nil while the game has no talents to read.
local function TraitTrees()
  if not C_Traits then return nil end
  -- pcall also covers a function this client lacks (nil)
  local function ask(f, ...)
    local ok, v = pcall(f, ...)
    if ok then return Pub(v) end
  end
  -- the active group's config is what the talent window shows; the class talents' one is the fallback
  local S, configs = C_SpecializationInfo, {}
  if S then configs[1] = ask(S.GetCombatConfigIDForSpecGroup, ask(S.GetActiveSpecGroup) or 1) end
  configs[#configs + 1] = C_ClassTalents and ask(C_ClassTalents.GetActiveConfigID)
  for _, config in ipairs(configs) do
    local info = ask(C_Traits.GetConfigInfo, config)
    local trees, total = {}, 0
    for _, treeID in ipairs(type(info) == "table" and info.treeIDs or {}) do
      local byGroup = {}
      for _, g in ipairs(ask(C_Traits.GetGroupDisplayInfoByTreeID, treeID) or {}) do
        local name = Pub(g.displayName)
        if g.groupID and type(name) == "string" and name ~= "" then
          local t = { name = name, points = 0, x = math.huge }
          byGroup[g.groupID], trees[#trees + 1] = t, t
        end
      end
      for _, nodeID in ipairs(next(byGroup) and ask(C_Traits.GetTreeNodes, treeID) or {}) do
        local node = ask(C_Traits.GetNodeInfo, config, nodeID)
        for _, groupID in ipairs(node and node.groupIDs or {}) do
          local t = byGroup[groupID]
          if node and t then
            local rank, x = Pub(node.currentRank), Pub(node.posX)
            if type(rank) == "number" then t.points, total = t.points + rank, total + rank end
            if type(x) == "number" and x < t.x then t.x = x end
          end
        end
      end
    end
    if total > 0 then
      table.sort(trees, function(a, b) return a.x < b.x end)
      return trees
    end
  end
  return nil
end

-- The talent tree with the most points; nil without points or when the game hides them.
-- GetTalentTabInfo: name, icon, points (Classic) or id, name, description, icon, points (later clients).
local function SpecName()
  local best, bestPts = nil, 0
  for _, t in ipairs(TraitTrees() or {}) do
    if t.points > bestPts then best, bestPts = t.name, t.points end
  end
  if best or not (GetTalentTabInfo and GetNumTalentTabs) then return best end
  local n = Pub(GetNumTalentTabs())
  if type(n) ~= "number" then return nil end
  for i = 1, n do
    local r = { pcall(GetTalentTabInfo, i) }
    local name, pts
    if r[1] and type(r[2]) == "string" then name, pts = r[2], r[4]
    elseif r[1] then name, pts = r[3], r[6] end
    name, pts = Pub(name), Pub(pts)
    if type(name) == "string" and type(pts) == "number" and pts > bestPts then
      best, bestPts = name, pts
    end
  end
  return best
end

local function ProfileKey()
  local spec = db.perSpec and SpecName()
  return spec and (charKey .. ": " .. spec) or charKey
end

-- Rows are known by their visible text only, in the client's language. A template's stats are therefore
-- also looked up as the game's own global strings (several candidates: the first name is English).
local STAT_GLOBALS = {
  ["Stamina"] = { "SPELL_STAT3_NAME" },
  ["Strength"] = { "SPELL_STAT1_NAME" },
  ["Agility"] = { "SPELL_STAT2_NAME" },
  ["Intellect"] = { "SPELL_STAT4_NAME" },
  ["Spirit"] = { "SPELL_STAT5_NAME" },
  ["Defense"] = { "DEFENSE", "STAT_DEFENSE" },
  ["Armor"] = { "ARMOR", "STAT_ARMOR" },
  ["Dodge"] = { "STAT_DODGE", "DODGE", "DODGE_CHANCE" },
  ["Parry"] = { "STAT_PARRY", "PARRY", "PARRY_CHANCE" },
  ["Hit Chance"] = { "STAT_HIT_CHANCE", "HIT_CHANCE" },
  ["Critical Strike"] = { "STAT_CRITICAL_STRIKE", "CRIT_CHANCE", "MELEE_CRIT_CHANCE" },
  ["Attack Power"] = { "STAT_ATTACK_POWER", "ATTACK_POWER", "MELEE_ATTACK_POWER", "ITEM_MOD_ATTACK_POWER_SHORT" },
  ["Ranged Attack Power"] = { "STAT_RANGED_ATTACK_POWER", "RANGED_ATTACK_POWER", "ITEM_MOD_RANGED_ATTACK_POWER_SHORT" },
  ["Main Hand"] = { "INVTYPE_WEAPONMAINHAND", "MAINHANDSLOT" },
  ["Off Hand"] = { "INVTYPE_WEAPONOFFHAND", "SECONDARYHANDSLOT" },
  ["Ranged"] = { "INVTYPE_RANGED", "RANGED", "RANGEDSLOT" },
  ["Spell Damage"] = { "STAT_SPELLDAMAGE", "STAT_SPELL_DAMAGE", "SPELL_DAMAGE", "BONUS_DAMAGE" },
  ["Spell Healing"] = { "STAT_SPELLHEALING", "STAT_SPELL_HEALING", "SPELL_HEALING", "BONUS_HEALING" },
}

-- every name a template stat may carry, lower case -> true, and the client's first one
local function StatNames(english)
  local names, own = { [english:lower()] = true }, nil
  for _, key in ipairs(STAT_GLOBALS[english] or EMPTY) do
    local v = Clean(_G[key])
    if v then
      names[v:lower()] = true
      own = own or v
    end
  end
  return names, own or english
end

-- The template against the rows seen in the character window: the names to keep (lower case) and the
-- client's names of the rows that stay; no rows matched: an empty list.
local function ResolveTemplate(t, known)
  local show, rows, seen = {}, {}, {}
  for i = 3, #t do
    local names = StatNames(t[i])
    for name in pairs(names) do show[name] = true end
    for _, cat in ipairs(known.cats) do
      for _, label in ipairs(known.stats[cat] or EMPTY) do
        if names[label:lower()] and not seen[label] then
          seen[label] = true
          rows[#rows + 1] = label
        end
      end
    end
  end
  return show, rows
end

-- A template saved with English names (applied before this, also on another client language): add the
-- client's names.
local function LocalizeShow(show)
  if not show then return end
  for english in pairs(STAT_GLOBALS) do
    if show[english:lower()] then
      for name in pairs((StatNames(english))) do show[name] = true end
    end
  end
end

-- Picks the profile for this character and spec; a new spec profile starts as a copy of the
-- character's own. True when the active profile changed.
local function SelectProfile()
  local profiles, key = accDB.profiles, ProfileKey()
  if not profiles[key] then profiles[key] = NewProfile(profiles[charKey]) end
  if prof == profiles[key] then return false end
  prof, profKey = profiles[key], key
  LocalizeShow(prof.show)
  return true
end

-- after a spec change or the per-spec switch: lay out with the new profile
local function UseProfile()
  if not SelectProfile() then return end
  Apply()
  if opt and opt:IsShown() then RefreshOptions() end
end

local function InitProfiles()
  accDB.profiles = accDB.profiles or {}
  charKey = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
  -- before 2.x the setup lived in StatTrimCharDB; it becomes this character's own profile
  -- (the old tables stay there untouched, so an older version still finds them)
  if not accDB.profiles[charKey] then accDB.profiles[charKey] = NewProfile(db) end
  SelectProfile()
end

-- Overwrites the active profile with a copy of another one.
local function CopyProfile(key)
  local src = accDB.profiles[key]
  if not src or src == prof then return end
  local p = NewProfile(src)
  prof.hidden, prof.order, prof.show = p.hidden, p.order, p.show
  Apply()
  if opt and opt:IsShown() then RefreshOptions() end
end

local function DeleteProfile(key)
  if key ~= profKey and key ~= charKey then accDB.profiles[key] = nil end
end

-- Role templates (Ben, #27): the only stats a role keeps; every other stat
-- is hidden, General and Resistances included, also rows seen later (a new power bar) and rows a
-- class lacks. A category with no stat left loses its title too (see DoRelayout). A template
-- only hides and shows: the order stays, and a box ticked afterwards wins over it.
-- The lists follow the Classic stat priorities, most important first (comment 8027378301);
-- Haste is left out on purpose (the player can tick it), MP5 has no row in Forever. Melee and
-- Hunter keep their weapon damage rows (comment 8027836309); a row the game does not show is skipped.
local TEMPLATES = {
  { "TANK", L["Tank"], "Stamina", "Defense", "Armor", "Dodge", "Parry", "Hit Chance" },
  { "MELEE", L["Melee"], "Hit Chance", "Strength", "Agility", "Critical Strike", "Attack Power", "Main Hand", "Off Hand", "Ranged" },
  { "HUNTER", L["Hunter"], "Hit Chance", "Agility", "Ranged Attack Power", "Critical Strike", "Ranged" },
  { "CASTER", L["Caster"], "Spell Damage", "Hit Chance", "Critical Strike", "Intellect" },
  { "HEALER", L["Healer"], "Spell Healing", "Intellect", "Spirit", "Critical Strike" },
}

local function ApplyTemplate(t)
  local show, rows = ResolveTemplate(t, db.known)
  if #rows == 0 then
    Say(L["Template not applied: no stat of the character window matches it. Open the character window once, then try again."])
    return
  end
  wipe(prof.hidden)
  prof.show = show
  Apply()
  if opt and opt:IsShown() then RefreshOptions() end
end

---------------------------------------------------------------------------
-- List window: every known category and stat with a checkbox (BencepoUI, like the
-- settings of the other Bencepo addons; "Report a bug" sits in its footer)
---------------------------------------------------------------------------
local BUG_URL = "https://github.com/Bencepo/StatTrim/issues/new/choose"
local ACCENT = { 0.118, 0.788, 0.235, 1 } -- the green of the logo
local OPT_W, OPT_H = 340, 640
-- the scrolling list of categories and stats takes the height of its rows, between these two;
-- only a longer list scrolls (Ben, Dec 2026: no empty area under the categories)
local LIST_MIN, LIST_MAX = 40, 300
-- the list's top in the banner: under the tiles and the line on where to reorder (menu audit)
local LIST_TOP = 76
local WHITE = "Interface\\Buttons\\WHITE8X8"
local CHECK_BACKDROP = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 }

-- A flat checkbox in the window's colours, with its label; the whole line is clickable.
local function GetCheck(i)
  local cb = opt.checks[i]
  if not cb then
    local T = opt.T
    cb = CreateFrame("Button", nil, opt.content, "BackdropTemplate")
    cb:SetSize(16, 16)
    cb:SetBackdrop(CHECK_BACKDROP)
    LibStub("BencepoUI-1.0"):Paint(cb, T.well, nil)
    cb:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1)
    cb.mark = cb:CreateTexture(nil, "OVERLAY")
    cb.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    cb.mark:SetPoint("CENTER", 1, 0)
    cb.mark:SetSize(20, 20)
    cb.mark:SetVertexColor(T.accent[1], T.accent[2], T.accent[3])
    cb.label = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cb.label:SetPoint("LEFT", cb, "RIGHT", 8, 0)
    cb:SetHitRectInsets(0, -230, -3, -3)
    function cb:SetChecked(v) self.checked = v and true or false; self.mark:SetShown(self.checked) end
    function cb:GetChecked() return self.checked end
    cb:SetScript("OnClick", function(self) SetHidden(self.key, self.checked) end)
    cb:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(T.accent[1], T.accent[2], T.accent[3], 1) end)
    cb:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(T.line[1], T.line[2], T.line[3], 1) end)
    opt.checks[i] = cb
  end
  cb:Show()
  return cb
end

local function PlaceCheck(cb, x, y, isCat)
  if cb.x ~= x or cb.y ~= y then
    cb:ClearAllPoints()
    cb:SetPoint("TOPLEFT", x, -y)
    cb.x, cb.y = x, y
  end
  if cb.isCat ~= isCat then
    cb.label:SetFontObject(isCat and "GameFontNormal" or "GameFontHighlightSmall")
    cb.isCat = isCat
  end
end

-- A +/- in front of each category opens or closes its stats (all closed at first).
local function GetFold(i)
  local f = opt.folds[i]
  if not f then
    f = CreateFrame("Button", nil, opt.content)
    f:SetSize(16, 16)
    f.text = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.text:SetPoint("CENTER")
    f.text:SetTextColor(opt.T.accent[1], opt.T.accent[2], opt.T.accent[3])
    f:SetScript("OnClick", function(self)
      accDB.openCats = accDB.openCats or {}
      accDB.openCats[self.cat] = not accDB.openCats[self.cat] or nil
      RefreshOptions()
    end)
    opt.folds[i] = f
  end
  f:Show()
  return f
end

function RefreshOptions()
  opt.profText:SetText("|cffffffff" .. Shown(profKey) .. "|r")
  opt.empty:SetShown(#db.known.cats == 0)
  local i, y = 0, 2
  local open = accDB.openCats or EMPTY
  for ci, cat in ipairs(db.known.cats) do
    local catHidden = prof.hidden[cat]
    local fold = GetFold(ci)
    fold:ClearAllPoints()
    fold:SetPoint("TOPLEFT", 0, -y)
    fold.cat = cat
    fold.text:SetText(open[cat] and "-" or "+")
    i = i + 1
    local cb = GetCheck(i)
    PlaceCheck(cb, 20, y, true)
    cb.key = cat
    cb:SetChecked(not catHidden); cb:Enable(); cb:SetAlpha(1)
    cb.label:SetText(cat)
    y = y + 24
    for _, stat in ipairs(open[cat] and db.known.stats[cat] or EMPTY) do
      i = i + 1
      local scb = GetCheck(i)
      PlaceCheck(scb, 40, y, false)
      scb.key = Key(cat, stat)
      scb:SetChecked(not StatHidden(cat, stat))
      -- the item level row keeps its English name as the key; every other name is the game's own
      scb.label:SetText(stat == ns.ILVL_ROW and L[ns.ILVL_ROW] or stat)
      -- a hidden category hides its stats too: their boxes are greyed out
      if catHidden then scb:Disable(); scb:SetAlpha(0.4) else scb:Enable(); scb:SetAlpha(1) end
      y = y + 21
    end
    y = y + 6
  end
  for j = i + 1, #opt.checks do opt.checks[j]:Hide() end
  for j = #db.known.cats + 1, #opt.folds do opt.folds[j]:Hide() end
  opt.content:SetHeight(max(y, 10))
  -- the list as tall as its rows (the empty text needs LIST_MIN), the window follows
  local listH = min(LIST_MAX, max(LIST_MIN, y))
  local top = opt.listBanner
  if top.h ~= LIST_TOP + listH then
    top.h = LIST_TOP + listH
    top:SetHeight(top.h)
    -- keep the top edge where it is, as a click on a section heading does
    local left, wtop = opt:GetLeft(), opt:GetTop()
    if left and wtop then
      opt:ClearAllPoints()
      opt:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, wtop)
    end
    opt:Relayout()
  end
end

local function ResetHidden()
  wipe(prof.hidden)
  prof.show = nil
  Apply()
  if opt and opt:IsShown() then RefreshOptions() end
end

local function ResetOrder()
  prof.order = { stats = {} }
  Apply()
end

local function SetMinimapShown(v)
  accDB.minimap.hide = not v
  if not LDBIcon then return end
  if v then LDBIcon:Show(ADDON) else LDBIcon:Hide(ADDON) end
end

local function BuildOptions()
  local UI = LibStub("BencepoUI-1.0")
  -- colours of the logo family with StatTrim's green; the player's style on top
  local THEME = UI:ApplyStyle({ accent = ACCENT }, accDB.style, UI:Look(accDB))
  opt = UI:CreateWindow({
    name = "StatTrimOptions", title = "StatTrim", addon = "StatTrim", subtitle = L["checked = visible"],
    width = OPT_W, height = OPT_H, theme = THEME, accent = ACCENT, db = accDB, posKey = "optPos", bugUrl = BUG_URL,
    tabs = true, site = "https://bencepo.github.io/stattrim/",
  })
  -- tabs instead of closed sections (menu audit, Dec 25): Stats (pages List and Profiles), Item
  -- levels, Look
  for _, t in ipairs({ { "stats", L["Stats"], "list" }, { "ilvl", L["Item levels"], "bag" }, { "look", L["Look"], "palette" } }) do
    opt:Tab(t[1], t[2], t[3])
  end
  local statPages = opt:Tab("stats"):SubTabs({ { "list", L["List"], "list" }, { "profiles", L["Profiles"], "layers" } })
  -- the list tools as tiles, where to reorder, and the list
  local top = statPages.list:Banner(LIST_TOP + LIST_MIN)
  opt.listBanner = top
  top:Tiles(4, 0, OPT_W - 32, 3, {
    { "eye", L["Show all"], ResetHidden, L["Every category and stat visible again."] },
    { "refresh", L["Rescan list"], function()
      db.known = { cats = {}, stats = {} }; wipe(knownSets); container = nil; discover = true; Apply(); RefreshOptions()
    end, L["Forgets the list and reads the stats panel again, e.g. after the game added a stat."] },
    { "list", L["Default order"], ResetOrder, L["Puts categories and stats back in the game's own order. What is hidden stays hidden."] },
  }, 50)
  local sf = CreateFrame("ScrollFrame", nil, top, "UIPanelScrollFrameTemplate")
  top:Text(4, -56, L["Reorder with the gear icon in the character window."], OPT_W - 32)
  sf:SetPoint("TOPLEFT", 4, -LIST_TOP)
  sf:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", -18, 0)

  -- Profiles: the active one, role templates, copy and remove, one per spec
  -- Labels above the controls, nothing side by side that could meet: the name of the active
  -- profile has two lines, and the profile lists (which grow to the longest name) a row each.
  local sec = statPages.profiles:Section("profiles", L["Profiles"], 180, "layers")
  sec:Text(16, -8, L["Active profile"])
  opt.profText = sec:Text(16, -21, "", OPT_W - 32)
  opt.profText:SetWordWrap(true)
  opt.profText:SetMaxLines(2)
  local function Ask(text, args, accept, fn)
    UI:Confirm(opt.T, { title = "StatTrim", text = text, args = args, accept = accept, onAccept = fn })
  end
  local function TemplateItems()
    local list = {}
    for i, t in ipairs(TEMPLATES) do list[i] = { t[1], t[2] } end
    return list
  end
  -- every profile but the active one; for removal also not this character's own
  local function Profiles(forRemove)
    local list = {}
    for key in next, accDB.profiles do
      if key ~= profKey and not (forRemove and key == charKey) then list[#list + 1] = { key, Shown(key) } end
    end
    tsort(list, function(a, b) return a[1] < b[1] end)
    return list
  end
  local function OtherProfiles() return Profiles(false) end
  local function RemovableProfiles() return Profiles(true) end
  local function None() return nil end
  sec:Dropdown(16, -50, L["Template"], 130, TemplateItems, None, function(v)
    for _, t in ipairs(TEMPLATES) do
      if t[1] == v then
        local _, rows = ResolveTemplate(t, db.known)
        if #rows == 0 then
          ApplyTemplate(t) -- only says why nothing happens
        else
          Ask(L["Apply the %s template to %s? Only %s stay visible; every other stat, General and Resistances included, is hidden. The order stays."],
            { t[2], Shown(profKey), table.concat(rows, ", ") }, L["Apply"], function() ApplyTemplate(t) end)
        end
      end
    end
  end, L["Shows only the few stats a role needs in the active profile and hides the rest. You can tick more afterwards."], L["Choose a role"])
  sec:Check(176, -66, L["One profile per spec"], L["Each talent tree gets its own profile, switched when your main tree changes. A new one starts as a copy of the character's profile."],
    function() return db.perSpec end, function(v) db.perSpec = v or nil; UseProfile() end)
  sec:Dropdown(16, -92, L["Copy from"], 148, OtherProfiles, None, function(v)
    Ask(L["Copy the hidden stats and the order of %s into %s? This replaces the setup of %s."],
      { Shown(v), Shown(profKey), Shown(profKey) }, L["Copy"], function() CopyProfile(v) end)
  end, L["Replaces the active profile with a copy of another character's or spec's profile."], L["Choose a profile"])
  sec:Dropdown(16, -134, L["Remove a profile"], 148, RemovableProfiles, None, function(v)
    Ask(L["Remove the profile %s? This cannot be undone."], { Shown(v) }, L["Remove"], function() DeleteProfile(v) end)
  end, L["Removes another profile, for example of a deleted character. The active profile and this character's own one stay."], L["Choose a profile"])

  -- Item levels (#33): one switch per place
  opt:Tab("ilvl")
  sec = opt:Section("itemlevels", L["Item levels"], 130, "bag")
  for i, p in ipairs(ns.ILvlPlaces) do
    local key = p[1]
    sec:Check(i % 2 == 1 and 16 or 176, -8 - floor((i - 1) / 2) * 24, p[2], p[3],
      function() return ns.ILvlGet(key) end, function(v) ns.ILvlSet(key, v) end)
  end
  sec:Dropdown(16, -84, L["Position on the icon"], 148, ns.ILVL_POSITIONS, ns.ILvlPos, ns.ILvlSetPos,
    L["Where the item level number sits on each item icon."])

  -- Look: style and window look, the minimap button, the import offer (Export and Import in the footer)
  opt:Tab("look")
  sec = opt:Section("style", L["Window"], 170, "palette")
  local function CurrentStyle() return accDB.style or "logo" end
  sec:Dropdown(16, -6, L["Style"], 130, UI:StyleChoices(), CurrentStyle, function(v)
    if v == CurrentStyle() then return end
    accDB.style = v
    UI:AskReload()
  end, L["Colours of StatTrim's window. Applies after reloading the interface."])
  sec:WindowLook(UI:Look(accDB), -58)
  -- the minimap switch sits here in every Bencepo addon (menu audit, Dec 25)
  sec = opt:Section("general", L["General"], 32, "gear")
  sec:Check(16, -8, L["Minimap button"], L["Show the StatTrim button at the minimap."],
    function() return not accDB.minimap.hide end, SetMinimapShown)
  -- the import offer on new characters (BencepoUI 33); Export and Import sit in the footer
  sec = opt:Section("share", L["Share settings"], 32, "users")
  sec:OfferCheck(16, -8)
  opt:Footer()

  opt.content = CreateFrame("Frame", nil, sf)
  opt.content:SetSize(OPT_W - 60, 10)
  sf:SetScrollChild(opt.content)
  opt.checks, opt.folds = {}, {}

  opt.empty = opt.content:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  opt.empty:SetPoint("TOPLEFT", 4, -4); opt.empty:SetWidth(OPT_W - 70); opt.empty:SetJustifyH("LEFT")
  opt.empty:SetText(L["Nothing detected yet. Open the character window with the stats view once."])

end

function ToggleOptions()
  if not prof then return end
  if not opt then BuildOptions() end
  if opt:IsShown() then opt:Hide() else RefreshOptions(); opt:Show() end
end

-- Entry in the game's addon menu (the button next to the minimap): the list window.
function StatTrim_OnCompartmentClick() ToggleOptions() end

local function RegisterMinimap()
  local LDB = LibStub("LibDataBroker-1.1", true)
  LDBIcon = LibStub("LibDBIcon-1.0", true)
  if not (LDB and LDBIcon) then return end
  local obj = LDB:NewDataObject(ADDON, {
    type = "launcher",
    text = ADDON,
    icon = "Interface\\AddOns\\StatTrim\\Icons\\minimap",
    OnClick = function(_, button)
      if button == "LeftButton" then ToggleOptions() end
    end,
    OnTooltipShow = function(tt)
      tt:AddLine(ADDON)
      tt:AddLine(L["|cffffffffLeft-click:|r settings"], 0.8, 0.8, 0.8)
    end,
  })
  LDBIcon:Register(ADDON, obj, accDB.minimap)
end

---------------------------------------------------------------------------
-- Debug
---------------------------------------------------------------------------
local function DumpChildren(...)
  for i = 1, select("#", ...) do
    local c = select(i, ...)
    if not c:IsForbidden() and c:IsShown() then
      local isStat, label = RowInfo(c)
      if label then
        local pt, rel, rp, x, y = c:GetPoint(1)
        Say(isStat and "  W" or "H", label, "|", pt, rel and rel.GetDebugName and rel:GetDebugName() or tostring(rel), rp,
          Pub(x) and format("%.1f", x), Pub(y) and format("%.1f", y), "h=" .. format("%.1f", Pub(c:GetHeight()) or -1))
      end
    end
  end
end

local function Dump()
  if not (CharacterFrame and CharacterFrame:IsVisible()) then
    Say("Open the character window (stats view), then /stt dump."); return
  end
  container = FindContainer()
  if not container then Say("No stats panel found."); return end
  Say("Container:", container:GetDebugName(), container:GetObjectType(),
    "Parent:", container:GetParent() and container:GetParent():GetDebugName())
  Say("Tall mode:", tall and "yes" or "no", "view height:", viewH and format("%.0f", viewH) or "-",
    "scroll:", format("%.0f/%.0f", scroll, maxScroll))
  DumpChildren(container:GetChildren())
end

---------------------------------------------------------------------------
-- Init
---------------------------------------------------------------------------
local ev = CreateFrame("Frame")
-- Report a bug, What's new, settings strings and the import offer on new characters (BencepoUI 33).
-- Read before InitProfiles makes this character's profile. The offer copies a character's profiles
-- (one per spec too) from a character of the same class; accDB.chars notes each one's class.
function ns.Shared()
  local UI = LibStub("BencepoUI-1.0")
  if not UI.Register then return end
  accDB.profiles = accDB.profiles or {}
  accDB.chars = type(accDB.chars) == "table" and accDB.chars or {}
  local me = (UnitName("player") or "?") .. " - " .. (GetRealmName() or "?")
  local _, class = UnitClass("player")
  local had = accDB.profiles[me] ~= nil or db.hidden ~= nil
  local function count(t) local n = 0 for _ in pairs(type(t) == "table" and t or {}) do n = n + 1 end return n end
  -- a character's profiles: its own and its spec ones ("Name - Realm: Tree")
  local function own(key)
    local out = {}
    for k, p in pairs(accDB.profiles) do
      if k == key then out[""] = p
      elseif k:sub(1, #key + 2) == key .. ": " then out[k:sub(#key + 3)] = p end
    end
    return out
  end
  UI:Register(ADDON, { sv = accDB, theme = function() return opt and opt.T or UI:ApplyStyle({ accent = ACCENT }, accDB.style, UI:Look(accDB)) end,
    bugUrl = BUG_URL, site = "https://bencepo.github.io/stattrim/", whatsNew = ns.WhatsNew,
    share = { version = 1, db = function() return accDB end, keys = { "style", "look" },
      names = { { "profiles", L["Profiles"] } } },
    offer = {
      has = function() return had end,
      sources = function()
        local list = {}
        for key, c in pairs(accDB.chars) do
          if key ~= me and type(c) == "table" and c.class == class and accDB.profiles[key] then
            list[#list + 1] = { key, Shown(key), c.seen or 0 }
          end
        end
        table.sort(list, function(a, b) return a[3] > b[3] end)
        return list
      end,
      data = function(key) return own(key) end,
      rows = function(data)
        local rows = {}
        for spec, p in pairs(data) do
          local now = accDB.profiles[spec == "" and me or (me .. ": " .. spec)]
          rows[#rows + 1] = { label = spec == "" and L["Profile"] or format(L["Profile: %s"], spec),
            now = now and format(L["%d hidden"], count(now.hidden)) or L["new"], new = format(L["%d hidden"], count(p.hidden)) }
        end
        table.sort(rows, function(a, b) return a.label < b.label end)
        return rows
      end,
      apply = function(data)
        local specs = false
        for spec, p in pairs(data) do
          local key = spec == "" and me or (me .. ": " .. spec)
          local dst, src = accDB.profiles[key], NewProfile(p)
          if dst then
            dst.hidden, dst.order, dst.show = src.hidden, src.order, src.show
          else
            accDB.profiles[key] = src
          end
          if spec ~= "" then specs = true end
        end
        if specs then db.perSpec = true end
        prof = nil
        UseProfile()
      end,
      reload = false,
    },
  })
  accDB.chars[me] = { class = class, seen = time() }
end

ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
-- talent changes for one profile per spec; not every client knows every event
local TALENT_EVENTS = { CHARACTER_POINTS_CHANGED = true, PLAYER_TALENT_UPDATE = true, ACTIVE_TALENT_GROUP_CHANGED = true,
  TRAIT_CONFIG_UPDATED = true, TRAIT_CONFIG_LIST_UPDATED = true }
for e in next, TALENT_EVENTS do pcall(ev.RegisterEvent, ev, e) end
-- one talent change fires several of these events at once: read the talents once, a frame later
local specPending = false
local function SpecCheck()
  specPending = false
  if prof and db.perSpec then UseProfile() end
end
ev:SetScript("OnEvent", function(self, event, arg)
  if event == "ADDON_LOADED" and arg == ADDON then
    self:UnregisterEvent("ADDON_LOADED")
    StatTrimDB = StatTrimDB or {}
    accDB = StatTrimDB
    accDB.minimap = accDB.minimap or {}
    -- 1.3.0 kept a separate showMinimap flag; LibDBIcon's own minimap.hide is now the only one.
    if accDB.showMinimap ~= nil then
      accDB.minimap.hide = not accDB.showMinimap
      accDB.showMinimap = nil
    end
    StatTrimCharDB = StatTrimCharDB or {}
    db = StatTrimCharDB
    -- One-time migration from account-wide StatTrimDB to per-character StatTrimCharDB.
    if not accDB.migrated and db.hidden == nil and (accDB.hidden or accDB.order or accDB.known) then
      if type(accDB.hidden) == "table" then db.hidden = CopyTable(accDB.hidden) end
      if type(accDB.known) == "table" then db.known = CopyTable(accDB.known) end
      if type(accDB.order) == "table" then db.order = CopyTable(accDB.order) end
      accDB.migrated = true
    end
    db.known = db.known or {}
    db.known.cats = db.known.cats or {}
    db.known.stats = db.known.stats or {}
    -- Remove leftover from v0.1
    local old = "Ohne Kategorie"
    if db.known.stats[old] then
      db.known.stats[old] = nil
      for i = #db.known.cats, 1, -1 do if db.known.cats[i] == old then tremove(db.known.cats, i) end end
    end
    discover = #db.known.cats == 0
  elseif TALENT_EVENTS[event] then
    if not specPending then specPending = true; C_Timer.After(0, SpecCheck) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    if not prof then return end
    -- Finish deferred restore or relayout once combat ends.
    if tall and not Active() then
      RestoreAll()
    elseif pendingRelayout then
      pendingRelayout = false
      if CharacterFrame and CharacterFrame:IsVisible() then Apply() end
    end
  elseif event == "PLAYER_LOGIN" then
    self:UnregisterEvent("PLAYER_LOGIN")
    pcall(ns.Shared)
    InitProfiles()
    -- the talents may come a moment after the login
    C_Timer.After(3, SpecCheck)
    RegisterMinimap()
    if not CharacterFrame then
      Say(L["CharacterFrame not found – addon inactive."])
      return
    end
    local driver = CreateFrame("Frame", nil, CharacterFrame)
    local acc = 0
    driver:SetScript("OnShow", function() acc = 0; Apply() end)
    driver:SetScript("OnHide", function()
      local wasEdit = editMode
      editMode = false
      if editBtn then editBtn:UnlockHighlight() end
      local read = discover and #db.known.cats > 0
      if read then discover = false end
      if (wasEdit or read) and prof then
        if not Active() then
          RestoreAll()
        elseif container then
          HideChildrenControls(container:GetChildren())
        end
      end
    end)
    driver:SetScript("OnUpdate", function(_, dt)
      acc = acc + dt
      if acc >= 0.1 then acc = 0; Apply(true) end
    end)
  end
end)

SLASH_STATTRIM1 = "/stattrim"
SLASH_STATTRIM2 = "/stt"
SLASH_STATTRIM3 = "/st"
-- /stt names: every known row and the game's global strings with that text (to check the templates on
-- another client language).
local function PrintNames()
  for _, cat in ipairs(db.known.cats) do
    for _, label in ipairs(db.known.stats[cat] or EMPTY) do
      local keys = {}
      for k, v in pairs(_G) do
        if type(k) == "string" and type(v) == "string" and Clean(v) == label then keys[#keys + 1] = k end
      end
      tsort(keys)
      Say(cat .. " / " .. label .. ": " .. (#keys > 0 and table.concat(keys, " ", 1, min(#keys, 6)) or "-"))
    end
  end
end

ns.Templates = { list = TEMPLATES, resolve = ResolveTemplate, localize = LocalizeShow }

SlashCmdList.STATTRIM = function(msg)
  if not prof then return end
  LibStub("BencepoUI-1.0"):Trail(ADDON, "/stt " .. tostring(msg or ""))
  msg = (msg or ""):lower():match("^%s*(.-)%s*$")
  if msg == "dump" then Dump()
  elseif msg == "names" then PrintNames()
  elseif msg == "reset" then ResetHidden()
  elseif msg == "list" or msg == "menu" or msg == "settings" then ToggleOptions()
  elseif msg == "order" then ResetOrder()
  else
    if not ToggleEditMode() then return end
    if not (CharacterFrame and CharacterFrame:IsVisible()) then
      Say(L["Edit mode applies once the character window is open."])
    end
  end
end

ns.Apply = function() Apply() end
