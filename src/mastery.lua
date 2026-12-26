masteryChanges = masteryChanges or {}
local M = masteryChanges
M.path = getMudletHomeDir() .. '/mastery_changes_history.lua'
M.history = M.history or {}
M.capture = nil
if not M.loaded then
  local f = io.open(M.path, 'r')
  if f then
    f:close()
    local loaded = {}
    local ok = pcall(table.load, M.path, loaded)
    if ok then M.history = loaded end
  end
  M.loaded = true
end

function M.save()
  local ok, result, err = pcall(table.save, M.path, M.history)
  if not ok or result == false or err then
    echo('\n[Mastery Changes] Could not save history; changes will still work this session.\n')
  end
end

function M.reset()
  M.history, M.capture = {}, nil
  M.save()
  echo('[Mastery Changes] Mastery and tactic baselines cleared. Check each table to record new baselines.\n')
end

function M.read(text)
  local increased = text:match("^%s*Your '([^\r\n]+)' mastery has increased!%s*$")
  if increased then
    -- This notification has no guild field. Reset only matching mastery
    -- names in saved guild tables, preserving their Percent baselines.
    local changed = false
    for key, history in pairs(M.history) do
      local old = key ~= '__tactics' and type(history) == 'table' and history[increased]
      if type(old) == 'table' then
        old.nextValue = 0
        changed = true
      end
    end
    -- A partially received table could contain pre-increase values.
    M.capture = nil
    if changed then M.save() end
    return
  end
  -- Tactic output has no guild title. Its column header starts a separate
  -- capture; never merge it into the last displayed mastery guild table.
  if text:match('^%s*|%s*Name of the tactic%s*|%s*Percent%s*|%s*To next%s*|%s*$') then
    M.capture = {guild='__tactics', rows={}, started=os.time()}
    return
  end
  local guild = text:match('^%s*|%s*Your masteries in the (.-) guild%s*|%s*$')
  if not guild and text:match('^%s*|%s*Your masteries in the Scions of the cursed blood%s*|%s*$') then
    guild = 'Scions of the cursed blood'
  end
  if guild then
    M.capture = {guild=guild, rows={}, started=os.time()}
    return
  end
  local c = M.capture
  if not c then return end
  if os.time() - c.started > 10 then M.capture = nil; return end
  local name, percent, nextValue = text:match('^%s*|%s*(.-)%s*|%s*(%d+)%%%s*|%s*(%d+)%%%s*|%s*$')
  if name then
    percent, nextValue = tonumber(percent), tonumber(nextValue)
    if name == '' or percent > 100 or nextValue > 100 then M.capture=nil; return end
    local history = M.history[c.guild]
    local old = type(history) == 'table' and history[name]
    local parts = {}
    if type(old) == 'table' and type(old.percent) == 'number' and type(old.nextValue) == 'number' then
      local dp, dn = percent-old.percent, nextValue-old.nextValue
      if dp ~= 0 then parts[#parts+1] = string.format('Percent: %+d%%', dp) end
      if dn ~= 0 then parts[#parts+1] = string.format('To Next: %+d%%', dn) end
    else
      parts[1] = 'Baseline recorded'
    end
    c.rows[name] = {percent=percent, nextValue=nextValue}
    if #parts > 0 then
      moveCursor(#getCurrentLine(), getLineNumber())
      insertText('  ' .. table.concat(parts, ' | '))
      moveCursorEnd()
    end
    return
  end
  if text:match('^%s*%+[%+%-]+%+%s*$') or text:match("^%s*`[%+%-]+'%s*$") then
    if next(c.rows) then
      M.history[c.guild] = c.rows
      M.capture = nil
      M.save()
    end
    return
  end
  if text:match('^%s*|%s*Name of the mastery%s*|%s*Percent%s*|%s*To next%s*|%s*$') then return end
  -- Interrupted tables never replace the last complete baseline.
  M.capture = nil
end
