-- Party Info — party formation HUD for Icesus.
-- v2.0  •  companion to icesus.core + Elemental Bonds.
--
-- Gags the party-channel vitals firehose from the main console and renders
-- each member as a compact HP / SP / EP block placed in a fixed 3x3 grid
-- that mirrors Icesus party formation positions (1,1 .. 3,3).
--
-- The panel appears while in a party and hides on explicit leave events.
-- Empty formation cells render as faint placeholders so the layout is
-- rock-steady regardless of party size.
--
-- Position data comes from two sources, both parsed here:
--   1. Live formation messages (steps/moves/guides to position R,C).
--   2. The `ps` party-status table (authoritative; also carries Fol/Lea
--      + the O/C/D column and per-member Hp/Sp/Ep).
-- Continuous vitals come from the gagged <party> feed (SP only, no PSP).

partyinfo = partyinfo or {}
partyinfo.version = "2.6-perf3"

-- Hot-reload teardown of a previous instance.
if type(partyinfo.teardown) == "function" then pcall(partyinfo.teardown) end

-- =============================================================
-- Config.
-- =============================================================
partyinfo.config = partyinfo.config or {
  width      = 540,   -- panel width (px); `party width N` overrides
  panelH     = 300,   -- panel HEIGHT (px). The panel floats as a top-level
                      -- overlay: its top aligns with the banner (y=0) and
                      -- the rest sits OVER the top-right of the main console,
                      -- so the console keeps its full height. `party height N`.
  cellGap    = 3,     -- px between grid cells
  headerH    = 16,    -- px for the "PARTY  name" header strip
  forgetSecs = 120,   -- drop a member after this long with no update AND
                      -- no known position (covers silent disconnects)
}
-- Fill new settings when upgrading an already-running script.
partyinfo.config.fontSize = partyinfo.config.fontSize or 8
partyinfo.config.mode = partyinfo.config.mode or "integrated"

function partyinfo.statColor(value)
  if value < 30 then return "#ef4444"
  elseif value <= 50 then return "#f97316"
  elseif value <= 80 then return "#fbbf24"
  else return "#166534" end
end

-- Grid is 3 rows (positions 1,. 2,. 3,.) x 3 cols (positions .,1 .,2 .,3).
partyinfo.ROWS = 3
partyinfo.COLS = 3

-- Reuse icesus palette when present; fall back to literals otherwise.
local IP = (type(icesus) == "table" and icesus.palette) or {}
partyinfo.palette = {
  bgMain     = IP.bgMain     or "#131629",
  bgPanel    = IP.bgPanel    or "#1a1e35",
  bgInput    = IP.bgInput    or "#0f1225",
  border     = IP.border     or "#2a2f4e",
  borderBright = IP.borderBright or "#3a3f5e",
  text       = IP.text       or "#c8cdd8",
  textDim    = IP.textDim    or "#8b90a5",
  textBright = IP.textBright or "#eef0f6",
  ice        = IP.ice        or "#7dd3fc",
  iceBright  = IP.iceBright  or "#bae6fd",
  amber      = IP.amber      or "#fbbf24",
  hpA = "#8b1a1a", hpB = "#dc2626",   -- HP gradient (low → high colour)
  spA = "#1e3a8a", spB = "#3b82f6",   -- SP gradient
  epA = "#7c5314", epB = "#b45309",   -- EP gradient
}

partyinfo.fontStack =
  (type(icesus) == "table" and icesus.fontStack)
  or '"JetBrains Mono", "DejaVu Sans Mono", "Courier New", monospace'

-- =============================================================
-- State.
--   members[name] = { hp, sp, ep, row, col, role, fronttag, last }
--     row/col = formation position (1..3) or nil if unknown.
--     role    = "Lea" | "Fol" | nil ;  fronttag = "O"|"C"|"D"|nil.
-- =============================================================
partyinfo.state = partyinfo.state or {
  members   = {},
  partyName = "",
  inParty   = false,   -- drives panel visibility; set true by any party
                       -- data, cleared by leave/disband/kick events.
}
partyinfo.hud   = nil
partyinfo.cells = {}    -- cells[r][c] = { bg, nameLbl, hp, sp, ep }
partyinfo.aliases = {}
partyinfo.timers  = {}

-- =============================================================
-- Helpers.
-- =============================================================
local function htmlEscape(s)
  return (tostring(s or ""):gsub("[<>&]",
    { ["<"] = "&lt;", [">"] = "&gt;", ["&"] = "&amp;" }))
end

-- Vertical glassy gradient (top brighter → bottom darker).
local function lgv(top, bot)
  return string.format(
    "qlineargradient(x1:0, y1:0, x2:0, y2:1, " ..
    "stop:0 %s, stop:0.45 %s, stop:1 %s)", top, top, bot)
end

-- Map a member's row,col to grid indices. Icesus positions are row,col:
-- "1,1" = front-left. Front row (row 1) is drawn at the TOP of the grid.
local function cellFor(m)
  if not m or not m.row or not m.col then return nil end
  local r = tonumber(m.row); local c = tonumber(m.col)
  if not r or not c or r % 1 ~= 0 or c % 1 ~= 0 or r < 1 or r > partyinfo.ROWS or c < 1 or c > partyinfo.COLS then
    return nil
  end
  return r, c
end

-- Right-edge offset + width so the panel tucks against the LEFT edge of
-- the Elemental Bonds buff bar (between that bar and the icesus banner).
local function anchor()
  local W = math.max(tonumber(partyinfo.config.width) or 540, 3 * (partyinfo.config.fontSize * 13 + 12))
  if W < 80 then W = 80 end
  local ebW = 0
  if type(bond) == "table" and bond.ui and bond.ui.WIDTH then
    ebW = tonumber(bond.ui.WIDTH) or 0
  end
  -- Geyser.Container does not support "-N" right-anchoring string constraints
  -- (only Label/MiniConsole do). Compute an absolute left-edge pixel instead:
  --   x = windowWidth - ebW - W
  -- so the panel's right edge touches the EB bar's left edge.
  local mw = 1920
  pcall(function() if getMainWindowSize then mw = getMainWindowSize() or mw end end)
  local absX = mw - ebW - W
  return absX, W
end

-- Move the already-built panel to the correct absolute x using the LIVE
-- window size. Called on every show so a stale build-time measurement never
-- causes the panel to appear in the wrong place.
function partyinfo.reposition()
  if partyinfo.config.mode == "floating" then return end
  if not partyinfo.hud or not partyinfo.hud.panel then return end
  local absX, W = anchor()
  pcall(function() partyinfo.hud.panel:move(absX, 0) end)
end

-- Shrink the icesus banner so its right edge meets OUR left edge, clearing
-- both this panel and the EB bar. Reversible on teardown.
function partyinfo.fitBanner(restore)
  if partyinfo.config.mode == "floating" and not restore then return end
  local banner = icesus and icesus.hud and icesus.hud.banner
  if not banner then return end
  if restore then
    if type(bond) == "table" and bond.ui and bond.ui.fitBanner then
      pcall(function() bond.ui.fitBanner() end)
    else
      pcall(function() banner:resize("100%", nil) end)
    end
    return
  end
  local W = math.max(tonumber(partyinfo.config.width) or 540, 3 * (partyinfo.config.fontSize * 13 + 12))
  local ebW = 0
  if type(bond) == "table" and bond.ui and bond.ui.WIDTH then
    ebW = tonumber(bond.ui.WIDTH) or 0
  end
  pcall(function() banner:resize("100%-" .. (W + ebW + 1), nil) end)
end

-- Push (or restore) icesus.hud.right so it starts below our panel instead
-- of being overlapped by it. We only move it when panelH exceeds the
-- existing borderTop (92 px) — EB already owns that strip.
-- restore=true returns the right column to its icesus.core defaults.
function partyinfo.fitRightColumn(restore)
  if partyinfo.config.mode == "floating" and not restore then return end
  local right = icesus and icesus.hud and icesus.hud.right
  if not right then return end
  local T = (icesus and icesus.config and icesus.config.borderTop) or 92
  local B = (icesus and icesus.config and icesus.config.borderBottom) or 64
  if restore then
    -- Return right column to its icesus defaults: y=T, height=100%-(T+B)
    pcall(function()
      right:move(nil, T)
      right:resize(nil, "100%-" .. (T + B))
    end)
    return
  end
  local PH = (partyinfo.hud and partyinfo.hud.actualHeight) or tonumber(partyinfo.config.panelH) or 300
  if PH <= T then return end   -- panel fits inside existing banner strip, nothing to do
  -- Move the right column down to start below our panel, shrink its height to match.
  pcall(function()
    right:move(nil, PH)
    right:resize(nil, "100%-" .. (PH + B))
  end)
end

-- =============================================================
-- HUD construction — a fixed 3x3 grid of cells, built once.
-- =============================================================
function partyinfo.setupHUD()
  if partyinfo.hud then return end
  local P = partyinfo.palette
  local C = partyinfo.config

  local top = 92
  pcall(function() if getBorderTop then top = getBorderTop() end end)
  if not top or top < 1 then top = 92 end

  local x, W = anchor()
  -- Minimum geometry grows with the font so names and bars never overlap.
  W = math.max(W, 3 * (C.fontSize * 13 + 12))
  -- Panel height: a fixed overlay that floats DOWN over the console. We
  -- clamp it to at least the banner height so it never sits above it, and
  -- the surplus below borderTop overlaps the console's top-right corner.
  local PH = tonumber(C.panelH) or 180
  PH = math.max(PH, (C.fontSize * 2 + 6 + 3 * (C.fontSize * 2 + 3)) * 3 + C.headerH + 12)
  if C.mode ~= "floating" and PH < top then PH = top end

  partyinfo.hud = { actualHeight = PH }
  -- Top-level overlay (parent omitted): the "-N" x anchor pins it to the
  -- right side over the console, NOT inside the reserved top border, so the
  -- console keeps its full height and we float on top of it.
  if C.mode == "floating" then
    partyinfo.hud.window = Geyser.UserWindow:new({
      name = "partyinfo.floating", titleText = "Party Info",
      x = 50, y = 50, width = W, height = PH,
      dockPosition = "floating", autoDock = false, restoreLayout = false,
    })
    partyinfo.hud.panel = Geyser.Container:new({
      name = "partyinfo.panel", x = 0, y = 0, width = "100%", height = "100%",
    }, partyinfo.hud.window)
    partyinfo.hud.window:hide()
  else
    partyinfo.hud.panel = Geyser.Container:new({
      name = "partyinfo.panel", x = x, y = 0, width = W, height = PH,
    })
  end
  partyinfo.hud.bg = Geyser.Label:new({
    name = "partyinfo.bg",
    x = 0, y = 0, width = "100%", height = "100%",
  }, partyinfo.hud.panel)
  partyinfo.hud.bg:setStyleSheet(string.format([[
    background: %s;
    border: 1px solid %s;
    border-radius: 4px;
  ]], P.bgMain, P.border))

  partyinfo.hud.header = Geyser.Label:new({
    name = "partyinfo.header",
    x = 5, y = 2, width = "100%-10", height = C.headerH,
  }, partyinfo.hud.panel)
  partyinfo.hud.header:setStyleSheet(string.format([[
    background: transparent;
    color: %s;
    font-family: %s;
    font-size: 9pt;
    font-weight: 700;
    qproperty-alignment: 'AlignLeft | AlignVCenter';
  ]], P.ice, partyinfo.fontStack))
  pcall(function() partyinfo.hud.header:setFontSize(8) end)
  partyinfo.hud.header:echo("PARTY")

  -- Cell geometry — driven by the panel's own height (PH), so the cells
  -- grow as the overlay extends down over the console.
  local gridTop = C.headerH + 4
  local gridH   = PH - gridTop - 2
  local gap     = C.cellGap
  local innerW  = (W - 2) - gap * (partyinfo.COLS + 1)
  local cellW   = math.floor(innerW / partyinfo.COLS)
  local cellH   = math.floor((gridH - gap * (partyinfo.ROWS - 1)) / partyinfo.ROWS)

  partyinfo.cells = {}
  for r = 1, partyinfo.ROWS do
    partyinfo.cells[r] = {}
    for c = 1, partyinfo.COLS do
      local cx = gap + (c - 1) * (cellW + gap)
      local cy = gridTop + (r - 1) * (cellH + gap)
      partyinfo.cells[r][c] = partyinfo.makeCell(r, c, cx, cy, cellW, cellH)
    end
  end

  -- Keep fresh widgets hidden until their first complete paint.
  partyinfo.hud.panel:hide()
  if partyinfo.state.inParty then
    partyinfo.fitBanner()
    partyinfo.fitRightColumn()
    partyinfo.redraw()
  end
end

-- Build one grid cell: backdrop label + name label + three thin gauges.
function partyinfo.makeCell(r, c, x, y, w, h)
  local P = partyinfo.palette
  local cell = { r = r, c = c, x = x, y = y, w = w, h = h }
  local tag = r .. "_" .. c

  cell.bg = Geyser.Label:new({
    name = "partyinfo.cellbg." .. tag,
    x = x, y = y, width = w, height = h,
  }, partyinfo.hud.panel)

  local pad = 3
  cell.nameLbl = Geyser.Label:new({
    name = "partyinfo.cellname." .. tag,
    x = x + pad, y = y + 2, width = w - pad * 2, height = partyinfo.config.fontSize * 2 + 4,
  }, partyinfo.hud.panel)
  cell.nameLbl:setStyleSheet(string.format([[
    background: transparent;
    color: %s;
    font-family: %s;
    font-size: %dpt;
    font-weight: 600;
    qproperty-alignment: 'AlignLeft | AlignVCenter';
  ]], P.textBright, partyinfo.fontStack, partyinfo.config.fontSize))
  pcall(function() cell.nameLbl:setFontSize(partyinfo.config.fontSize) end)

  local barH = partyinfo.config.fontSize * 2 + 2
  local barY0 = y + partyinfo.config.fontSize * 2 + 6
  local function bar(key, idx, gradA, gradB)
    local gg = Geyser.Gauge:new({
      name = "partyinfo." .. key .. "." .. tag,
      x = x + pad, y = barY0 + idx * (barH + 1),
      width = w - pad * 2, height = barH,
    }, partyinfo.hud.panel)
    gg.front:setStyleSheet(string.format([[
      background: %s;
      border: 1px solid rgba(0,0,0,0.45);
      border-radius: 2px;
    ]], lgv(gradB, gradA)))
    gg.back:setStyleSheet(string.format([[
      background: %s;
      border: 1px solid %s;
      border-radius: 2px;
    ]], P.bgInput, P.border))
    gg.text:setStyleSheet(string.format([[
      color: %s;
      font-family: %s;
      font-size: %dpt;
      qproperty-alignment: 'AlignCenter';
    ]], P.textBright, partyinfo.fontStack, partyinfo.config.fontSize))
    pcall(function() gg.text:setFontSize(partyinfo.config.fontSize) end)
    gg:setValue(0, 1, "")
    return gg
  end
  cell.hp = bar("hp", 0, P.hpA, P.hpB)
  cell.sp = bar("sp", 1, P.spA, P.spB)
  cell.ep = bar("ep", 2, P.epA, P.epB)
  return cell
end

-- =============================================================
-- Draw — paint every cell from current state. Empty cells become faint
-- placeholders; always full 3x3 so nothing shifts. Leader cell gets an
-- ice-tinted border + star.
-- =============================================================
-- One deadline per burst, never pushed back by subsequent updates.
function partyinfo.redraw()
  if not partyinfo.hud or not partyinfo.state.inParty or partyinfo.timers.draw then return end
  partyinfo.timers.draw = tempTimer(0.05, function()
    partyinfo.timers.draw = nil
    partyinfo.renderNow()
  end)
end

function partyinfo.cancelDraw()
  if partyinfo.timers.draw then killTimer(partyinfo.timers.draw) end
  partyinfo.timers.draw = nil
end

-- Compare the final display values before touching Geyser widgets. State is
-- still updated immediately by the incoming triggers, including last-seen time.
function partyinfo.renderNow()
  if not partyinfo.hud or not partyinfo.state.inParty then return end
  local P = partyinfo.palette
  local occupant, count = {}, 0
  for name, m in pairs(partyinfo.state.members) do
    count = count + 1
    local r, c = cellFor(m)
    if r then occupant[r .. "," .. c] = name end
  end
  local nm = partyinfo.state.partyName
  local header = string.format(
    [[<span style="color:%s;font-weight:700">PARTY</span>]] ..
    [[<span style="color:%s">%s%s</span>]],
    P.ice, P.textDim, (nm ~= "" and ("  " .. htmlEscape(nm)) or ""),
    count > 0 and ("  ·  " .. count) or "")
  if partyinfo.hud.lastHeader ~= header then
    partyinfo.hud.header:echo(header)
    partyinfo.hud.lastHeader = header
  end
  for r = 1, partyinfo.ROWS do
    for c = 1, partyinfo.COLS do
      local cell = partyinfo.cells[r][c]
      local name = occupant[r .. "," .. c]
      local m = name and partyinfo.state.members[name]
      local style, label
      if m then
        local leader = m.role == "Lea"
        style = string.format("background: %s; border: 1px solid %s; border-radius: 3px;",
          P.bgPanel, leader and P.iceBright or P.borderBright)
        local star = leader and string.format([[<span style="color:%s"> ★</span>]], P.amber) or ""
        local tag = (m.fronttag and m.fronttag ~= "") and string.format(
          [[<span style="color:%s"> %s</span>]], P.textDim, htmlEscape(m.fronttag)) or ""
        label = string.format([[<span style="color:%s">%s</span>%s%s]],
          m.isSelf and P.amber or P.textBright, htmlEscape(m.displayName or name), star, tag)
      else
        style = string.format("background: rgba(255,255,255,0.015); border: 1px dashed %s; border-radius: 3px;", P.border)
        label = string.format([[<span style="color:#3a3f5e;font-size:7pt">%d,%d</span>]], r, c)
      end
      local old = cell.display or {}
      if old.style ~= style then cell.bg:setStyleSheet(style); old.style = style end
      if old.label ~= label then cell.nameLbl:echo(label); old.label = label end
      local occupied = m ~= nil
      for _, key in ipairs({ "hp", "sp", "ep" }) do
        local g = cell[key]
        local value = m and math.min(math.max(tonumber(m[key]) or 0, 0), 100) or 0
        local color = partyinfo.statColor(value)
        if old[key .. "Color"] ~= color then
          g.front:setStyleSheet("background: " .. color .. "; border: 1px solid rgba(0,0,0,0.45); border-radius: 2px;")
          old[key .. "Color"] = color
        end
        if old[key] ~= value or old.occupied ~= occupied then
          g:setValue(value, occupied and 100 or 1,
            occupied and string.format("%s %d%%", key:sub(1,1):upper(), value) or "")
          old[key] = value
        end
        if old.occupied ~= occupied then
          if occupied then g:show() else g:hide() end
        end
      end
      old.occupied = occupied
      cell.display = old
    end
  end
  if not partyinfo.hud.visible then
    if partyinfo.hud.window then partyinfo.hud.window:show() end
    partyinfo.hud.panel:show()
    partyinfo.hud.visible = true
  end
end

-- =============================================================
-- Party membership → panel visibility.
--   enterParty(): any party data proves we're in a party → show panel.
--   exitParty():  a leave/disband/kick event → clear state, hide panel.
-- The panel widget always exists; we only toggle its visibility, so the
-- show/hide is a real state transition (joined/left), not transient data.
-- =============================================================
function partyinfo.enterParty()
  if partyinfo.state.inParty then return end
  partyinfo.state.inParty = true
  partyinfo.reposition()         -- snap to live window size before showing
  partyinfo.redraw()
  partyinfo.fitBanner()          -- reclaim banner room for the panel
  partyinfo.fitRightColumn()     -- push right column below our panel
end

function partyinfo.exitParty()
  partyinfo.cancelDraw()
  partyinfo.state.inParty = false
  partyinfo.state.members = {}
  partyinfo.state.partyName = ""
  if partyinfo.hud and partyinfo.hud.panel then
    partyinfo.hud.panel:hide()
    if partyinfo.hud.window then partyinfo.hud.window:hide() end
    partyinfo.hud.visible = false
  end
  partyinfo.fitBanner(true)      -- give the banner its full width back
  partyinfo.fitRightColumn(true) -- restore right column to icesus defaults
  partyinfo.redraw()
end

-- =============================================================
-- Ingest: continuous vitals from the gagged <party> feed.
-- =============================================================
function partyinfo.onVitalsLine(name, payload)
  if partyinfo.gmcpActive then return end
  if not name or name == "" then return end
  partyinfo.enterParty()
  payload = tostring(payload or "")
  local hp = payload:match("HP:%[[^%]]*%]%s*(%d+)%%")
  local sp = payload:match("SP:%[[^%]]*%]%s*(%d+)%%")
  local ep = payload:match("EP:%[[^%]]*%]%s*(%d+)%%")

  local m = partyinfo.state.members[name]
  if not m then
    m = { hp = 0, sp = 0, ep = 0 }
    partyinfo.state.members[name] = m
  end
  if hp then m.hp = tonumber(hp) end
  if sp then m.sp = tonumber(sp) end
  if ep then m.ep = tonumber(ep) end
  m.last = os.time()
  partyinfo.redraw()
end

-- =============================================================
-- Ingest: formation position from a live message. Captured Name is always
-- the one being POSITIONED (works for steps/moves/guides forms).
-- =============================================================
function partyinfo.onPosition(name, row, col)
  if partyinfo.gmcpActive then return end
  if not name or name == "" then return end
  partyinfo.enterParty()
  local m = partyinfo.state.members[name]
  if not m then
    m = { hp = 0, sp = 0, ep = 0 }
    partyinfo.state.members[name] = m
  end
  m.row = tonumber(row)
  m.col = tonumber(col)
  m.last = os.time()
  partyinfo.redraw()
end

-- =============================================================
-- Ingest: a row of the `ps` table (authoritative position + role + vitals).
-- =============================================================
function partyinfo.onStatusRow(name, row, col, role, fronttag, hp, sp, ep)
  if partyinfo.gmcpActive then return end
  if not name or name == "" then return end
  partyinfo.enterParty()
  local m = partyinfo.state.members[name]
  if not m then
    m = { hp = 0, sp = 0, ep = 0 }
    partyinfo.state.members[name] = m
  end
  m.row = tonumber(row)
  m.col = tonumber(col)
  m.role = role
  m.fronttag = fronttag
  if hp then m.hp = tonumber(hp) end
  if sp then m.sp = tonumber(sp) end
  if ep then m.ep = tonumber(ep) end
  m.last = os.time()
  partyinfo.redraw()
end

function partyinfo.onPartyName(nm)
  if partyinfo.gmcpActive then return end
  partyinfo.enterParty()
  partyinfo.state.partyName = tostring(nm or "")
  partyinfo.redraw()
end

-- =============================================================
-- Ingest: leaving / unforming.
--
-- onSelfLeave():  YOU left, were kicked, or the party disbanded → the
--   whole panel goes away. Wire every "you're no longer in a party" line
--   to this (see the trigger group). Currently wired:
--     "You leave the party."
--   Stubs to add as you find the exact text (Icesus wording may vary):
--     - kicked:    "<Leader> kicks you out of the party."  / "You have been
--                   kicked from the party."
--     - disbanded: "The party has been disbanded."         / "<Leader>
--                   disbands the party."
--   All of them should just call partyinfo.onSelfLeave() — no args needed.
--
-- onLeft(name):   ANOTHER member left → remove just them from the grid.
--   If that empties the party (only happens if you were somehow the last
--   tracked member) the panel stays until an explicit self-leave.
-- =============================================================
function partyinfo.onSelfLeave()
  if partyinfo.gmcpActive then return end
  partyinfo.exitParty()
  cecho("\n<grey>[party] left party — panel hidden.<reset>\n")
end

function partyinfo.onLeft(name)
  if partyinfo.gmcpActive then return end
  if not name then return end
  partyinfo.state.members[name] = nil
  partyinfo.redraw()
end

function partyinfo.onUnform(name)
  if partyinfo.gmcpActive then return end
  if not name then return end
  local m = partyinfo.state.members[name]
  if m then m.row = nil; m.col = nil; partyinfo.redraw() end
end

-- Drop members silent (no vitals, no position) for a long time.
function partyinfo.pruneStale()
  if partyinfo.gmcpActive then return end
  local now = os.time()
  local cutoff = tonumber(partyinfo.config.forgetSecs) or 120
  local changed = false
  for name, m in pairs(partyinfo.state.members) do
    if (not m.row) and (now - (m.last or 0)) > cutoff then
      partyinfo.state.members[name] = nil
      changed = true
    end
  end
  if changed then partyinfo.redraw() end
end

-- =============================================================
-- Commands.
-- =============================================================
function partyinfo.clear()
  partyinfo.state.members = {}
  partyinfo.redraw()
  cecho("\n<cyan>[party]<reset> tracked members cleared.\n")
end

function partyinfo.help()
  cecho("\n<cyan>Party Info commands<reset>\n")
  cecho("  phelp         Show this command list.\n")
  cecho("  party floating / party integrated   Choose window placement.\n")
  cecho("  party font N       Set text size (8-24; default 12).\n")
  cecho("  Window dimensions grow as needed to fit the selected font.\n")
  cecho("  All resources: dark green >80%. Yellow 51-80%, orange 30-50%, red <30%. Gold name = you (GMCP).\n")
  cecho("  party clear        Clear tracked members from the panel; does not leave the party.\n")
  cecho("  party width N      Set panel width in pixels (minimum 80). Example: party width 360\n")
  cecho("  party height N     Set requested height in pixels (minimum 60). Example: party height 220\n")
  cecho("                     Actual height is at least the top border height.\n")
  cecho("\n  ps                 Game command: refresh party positions, roles and vitals.\n")
  cecho("  The panel appears when party data arrives and hides when you leave.\n")
  cecho("  Display settings survive script reloads in this session, but reset after restarting the profile.\n")
  cecho("  GMCP Party.Info is preferred; text is used until the first valid packet.\n")
  cecho("  Party data supplies HP/SP/EP only. PSP belongs to your personal vitals.\n")
  cecho(string.format("  Current settings: width %d px, requested height %d px.\n",
    partyinfo.config.width, partyinfo.config.panelH))
end

function partyinfo.setMode(mode)
  if mode ~= "floating" and mode ~= "integrated" then return end
  partyinfo.teardownHUD()
  partyinfo.config.mode = mode
  partyinfo.setupHUD()
  cecho("\n<cyan>[party]<reset> Display mode: " .. mode .. ".\n")
end

function partyinfo.setFont(n)
  local size = tonumber(n)
  if not size or size < 8 or size > 24 then
    cecho("\n<yellow>[party]<reset> Use party font 8 through 24.\n")
    return
  end
  partyinfo.config.fontSize = math.floor(size)
  partyinfo.teardownHUD()
  partyinfo.setupHUD()
  cecho("\n<cyan>[party]<reset> Font size: " .. partyinfo.config.fontSize .. ".\n")
end

function partyinfo.setWidth(n)
  local w = tonumber(n)
  if not w or w < 80 then
    cecho("\n<yellow>[party]<reset> Usage: party width <pixels>  (e.g. party width 360)\n")
    cecho("<grey>[party] current width: " .. tostring(partyinfo.config.width) .. "<reset>\n")
    return
  end
  partyinfo.config.width = math.floor(w)
  partyinfo.teardownHUD()
  partyinfo.setupHUD()
  cecho("\n<cyan>[party]<reset> panel width set to <yellow>" .. partyinfo.config.width .. "<reset> px.\n")
end

function partyinfo.setHeight(n)
  local h = tonumber(n)
  if not h or h < 60 then
    cecho("\n<yellow>[party]<reset> Usage: party height <pixels>  (e.g. party height 220)\n")
    cecho("<grey>[party] current height: " .. tostring(partyinfo.config.panelH) .. "<reset>\n")
    return
  end
  partyinfo.config.panelH = math.floor(h)
  partyinfo.teardownHUD()
  partyinfo.setupHUD()
  if partyinfo.state and partyinfo.state.inParty then
    partyinfo.redraw()
    partyinfo.fitRightColumn()
  end
  cecho("\n<cyan>[party]<reset> panel height set to <yellow>" .. partyinfo.config.panelH .. "<reset> px.\n")
end

-- =============================================================
-- Teardown.
-- =============================================================
function partyinfo.teardownHUD()
  partyinfo.cancelDraw()
  if not partyinfo.hud then return end
  for r = 1, partyinfo.ROWS do
    if partyinfo.cells[r] then
      for c = 1, partyinfo.COLS do
        local cell = partyinfo.cells[r][c]
        if cell then
          for _, w in pairs(cell) do
            if type(w) == "table" and type(w.hide) == "function" then
              pcall(function() w:hide() end)
            end
          end
        end
      end
    end
  end
  partyinfo.cells = {}
  for _, w in pairs(partyinfo.hud) do
    if type(w) == "table" and type(w.hide) == "function" then pcall(function() w:hide() end) end
  end
  local owner = partyinfo.hud.window or partyinfo.hud.panel
  if owner and owner.delete then owner:delete() end
  partyinfo.hud = nil
  partyinfo.fitBanner(true)
  partyinfo.fitRightColumn(true)
end

function partyinfo.uninstall()
  for _, id in pairs(partyinfo.handlers or {}) do killAnonymousEventHandler(id) end
  partyinfo.handlers = {}
  for _, t in pairs(partyinfo.timers) do if t then pcall(killTimer, t) end end
  partyinfo.timers = {}
  if partyinfo.aliases then
    for _, a in pairs(partyinfo.aliases) do pcall(killAlias, a) end
    partyinfo.aliases = {}
  end
  partyinfo.teardownHUD()
end

partyinfo.teardown = partyinfo.uninstall

-- Party.Info is a complete heartbeat snapshot, including explicit party=0.
-- Snapshot-local keys keep unidentified members named Something distinct.
function partyinfo.onGMCP()
  local data = gmcp and gmcp.Party and gmcp.Party.Info
  if type(data) ~= "table" then return end
  if data.party == 0 or data.party == "0" then
    partyinfo.gmcpActive = true
    if partyinfo.state.inParty or next(partyinfo.state.members) then partyinfo.exitParty() end
    return
  end
  if type(data.party) ~= "string" or type(data.members) ~= "table" then return end
  local members = {}
  for i, m in ipairs(data.members) do
    if type(m) == "table" and type(m.name) == "string" then
      local row, col = tonumber(m.row), tonumber(m.col)
      if not row or not col or row % 1 ~= 0 or col % 1 ~= 0
        or row < 1 or row > 3 or col < 1 or col > 3 then row, col = nil, nil end
      members["gmcp:" .. i] = {
        displayName = m.name, row = row, col = col,
        isSelf = m.self == true or tonumber(m.self) == 1,
        hp = tonumber(m.hp) or 0, sp = tonumber(m.sp) or 0, ep = tonumber(m.ep) or 0,
        role = (m.leader == true or tonumber(m.leader) == 1) and "Lea" or m.role,
        -- Do not invent an O/C/D tag from a stance with different semantics.
        fronttag = "", last = os.time(),
      }
    end
  end
  partyinfo.gmcpActive = true
  partyinfo.state.members = members
  partyinfo.state.partyName = data.party
  partyinfo.enterParty()
  partyinfo.cancelDraw()
  partyinfo.renderNow() -- one complete packet: no batching delay needed
end

function partyinfo.resetGMCP()
  partyinfo.gmcpActive = false
  partyinfo.exitParty()
end

-- =============================================================
-- Install. Panel is built hidden and only appears once party data proves
-- we're in a party (any vitals / ps row / formation msg / party name).
-- =============================================================
function partyinfo.install()
  local wasInParty = partyinfo.state and partyinfo.state.inParty
  partyinfo.uninstall()
  partyinfo.setupHUD()
  -- Default hidden. If we were already in a party before a hot-reload,
  -- keep showing so editing the script mid-session doesn't blank the panel.
  if wasInParty then
    partyinfo.state.inParty = true
    partyinfo.reposition()       -- snap to live window size on hot-reload
    partyinfo.redraw()
    partyinfo.fitRightColumn()   -- push right column below panel on hot-reload
  else
    partyinfo.state.inParty = false
    partyinfo.hud.panel:hide()
    partyinfo.fitBanner(true)    -- don't reserve banner room while hidden
    partyinfo.fitRightColumn(true) -- ensure right column is at icesus defaults
  end

  -- Commands are owned by the XML AliasPackage; do not register duplicates.

  partyinfo.timers.prune = tempTimer(20, function() partyinfo.pruneStale() end, true)
  partyinfo.handlers = {
    registerAnonymousEventHandler("gmcp.Party.Info", "partyinfo.onGMCP"),
    registerAnonymousEventHandler("sysDisconnectionEvent", "partyinfo.resetGMCP"),
    registerAnonymousEventHandler("sysConnectionEvent", "partyinfo.resetGMCP"),
    registerAnonymousEventHandler("sysUninstallPackage", function(_, name)
      if name == "IcesusUI" then partyinfo.uninstall() end
    end),
  }

  cecho("\n<cyan>Party Info<reset> v" .. partyinfo.version ..
    " ready. <grey>Type phelp for commands. Panel appears when you join a party.<reset>\n")
end

partyinfo.install()
