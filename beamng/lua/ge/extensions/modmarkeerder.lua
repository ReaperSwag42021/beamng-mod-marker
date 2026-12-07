local M = {}
local jbeamIO = require('jbeam/io')
local queue = require('modMarker/queue')
local markerIcon
local resetPopup = false
local expanded = false
local currentFileKey, expandedFileKey
local lastVehicleId, lastVehicleData, currentPath, currentName
local removalStyle = {
  label = 'For deletion', action = 'Mark for deletion', pending = 'Marked for deletion',
  onExit = 'Delete on exit',
  color = {1, 0.53, 0.55}, background = {0.24, 0.15, 0.20}, button = {0.40, 0.22, 0.28}
}
local workStyle = {
  label = 'Needs work', action = 'Mark as needing work', pending = 'Marked as needing work',
  onExit = 'Move on exit',
  color = {1, 0.79, 0.42}, background = {0.24, 0.21, 0.16}, button = {0.40, 0.31, 0.19}
}
local restoreStyle = {pending = 'Return queued for exit', onExit = 'Return on exit', color = workStyle.color}
local categoryStyles = {removal = removalStyle, work = workStyle, restore = restoreStyle}
local muted = {0.68, 0.73, 0.79}

local function message(text)
  ui_message('Mod Marker: ' .. text, 5, 'modmarkeerder')
end

local function currentVehiclePackage()
  local vehicle = be:getPlayerVehicle(0)
  if not vehicle then return end
  local id = vehicle:getID()
  local data = core_vehicle_manager.getVehicleData(id)
  if id ~= lastVehicleId or data ~= lastVehicleData then
    lastVehicleId, lastVehicleData = id, data
    local model = vehicle:getJBeamFilename()
    local rootJbeam
    if data and data.ioCtx and data.mainPartName then
      local ok, _, filename = pcall(jbeamIO.getPart, data.ioCtx, data.mainPartName)
      if ok then rootJbeam = filename end
    end
    currentPath = queue.archiveForFile(rootJbeam or ('/vehicles/' .. model .. '/info.json'))
    local info = core_vehicles.getModel(model)
    currentName = info and info.model and info.model.Name or model
  end
  return currentPath, currentName
end

local function announce(ok, failure, success)
  message(ok and success or failure)
end

local function undo(key)
  local ok, failure = queue.undo(key)
  announce(ok, failure, 'Mark removed.')
end

local function mark(path, name, category)
  local ok, failure = queue.mark(path, name, category)
  announce(ok, failure, categoryStyles[category].onExit .. '.')
end

local function toggleCurrent(category)
  local path, name = currentVehiclePackage()
  if not path then
    message('Select a vehicle from a supported mod ZIP first.')
    return
  end
  local marks = queue.get()
  local existing = marks and marks[path:lower()]
  if existing and existing.category == category then
    undo(path:lower())
  else
    mark(path, name, category)
  end
end

local function keyboardBinding(action)
  for _, device in ipairs(core_input_bindings and core_input_bindings.bindings or {}) do
    if device.devname:match('^keyboard') then
      for _, binding in ipairs(device.contents.bindings) do
        if binding.action == action and not binding.unused then
          return (binding.control:upper():gsub('%s+', '+'))
        end
      end
    end
  end
  return 'Unbound'
end

local function centeredLine(im, text)
  local offset = (im.GetContentRegionAvail().x - im.CalcTextSize(text).x) * 0.5
  im.SetCursorPosX(im.GetCursorPosX() + math.max(0, offset))
  im.TextUnformatted(text)
end

local function centeredText(im, text, color)
  if color then im.PushStyleColor2(im.Col_Text, im.ImVec4(color[1], color[2], color[3], 1)) end
  local width = im.GetContentRegionAvail().x
  for line in tostring(text):gmatch('[^\r\n]+') do
    if im.CalcTextSize(line).x <= width then
      centeredLine(im, line)
    else
      local chunk = ''
      for char in line:gmatch('[%z\1-\127\194-\244][\128-\191]*') do
        if chunk ~= '' and im.CalcTextSize(chunk .. char).x > width then
          local head, tail = chunk:match('^(.*)%s(%S*)$')
          centeredLine(im, head or chunk)
          chunk = tail or ''
        end
        if chunk ~= '' or not char:match('%s') then chunk = chunk .. char end
      end
      if chunk ~= '' then centeredLine(im, chunk) end
    end
  end
  if color then im.PopStyleColor() end
end

local function fileDetails(im, path, visible)
  if im.Button(visible and 'Hide ZIP filename' or 'Show ZIP filename', im.ImVec2(-1, 0)) then
    visible = not visible
  end
  if visible then centeredText(im, path:match('[^/]+$') or path, muted) end
  return visible
end

local function drawList(im, entries)
  im.Separator()
  if #entries == 0 then
    centeredText(im, 'No pending marks.', muted)
  else
    im.BeginChild1('##MarkedPackages', im.ImVec2(-1, math.min(260, #entries * 108 + 28)), true)
    for _, entry in ipairs(entries) do
      local item = entry.mark
      im.PushID1(entry.key)
      centeredText(im, item.name)
      local style = categoryStyles[item.category]
      centeredText(im, style.onExit, style.color)
      local visible = fileDetails(im, item.path, expandedFileKey == entry.key)
      if visible then expandedFileKey = entry.key
      elseif expandedFileKey == entry.key then expandedFileKey = nil end
      if im.Button('Undo', im.ImVec2(-1, 0)) then undo(entry.key) end
      if item.failure then centeredText(im, item.failure, muted) end
      im.Separator()
      im.PopID()
    end
    im.EndChild()
  end
  im.Spacing()
  centeredText(im, 'Keyboard shortcuts')
  centeredText(im, keyboardBinding('modmarkeerder_toggle') .. '  Mark or undo deletion', removalStyle.color)
  centeredText(im, keyboardBinding('modmarkeerder_needs_work') .. '  Mark or undo needs work', workStyle.color)
end

local function actionButton(im, label, disabled, size)
  im.BeginDisabled(disabled)
  local clicked = im.Button(label, size)
  im.EndDisabled()
  return not disabled and clicked
end

local function drawCategoryIcon(im, category, color, size)
  local pos = im.GetCursorScreenPos()
  local x = pos.x + (im.GetContentRegionAvail().x - size) * 0.5
  local y = pos.y
  local draw = im.GetWindowDrawList()
  local ink = im.GetColorU322(im.ImVec4(color[1], color[2], color[3], 1))
  local function line(x1, y1, x2, y2)
    im.ImDrawList_AddLine(draw, im.ImVec2(x + x1 * size, y + y1 * size),
      im.ImVec2(x + x2 * size, y + y2 * size), ink, math.max(1.5, size * 0.09))
  end
  if category == 'removal' then
    line(0.18, 0.26, 0.82, 0.26)
    line(0.39, 0.13, 0.61, 0.13)
    line(0.25, 0.38, 0.30, 0.84)
    line(0.30, 0.84, 0.70, 0.84)
    line(0.70, 0.84, 0.75, 0.38)
    line(0.50, 0.43, 0.50, 0.70)
  else
    line(0.19, 0.86, 0.59, 0.44)
    line(0.59, 0.44, 0.77, 0.47)
    line(0.77, 0.47, 0.88, 0.35)
    line(0.59, 0.44, 0.52, 0.26)
    line(0.52, 0.26, 0.64, 0.13)
    line(0.64, 0.13, 0.64, 0.25)
    line(0.64, 0.25, 0.76, 0.35)
    line(0.76, 0.35, 0.88, 0.35)
  end
  im.Dummy(im.ImVec2(1, size))
end

local function drawCategory(im, category, style, count, disabled, width)
  local iconSize = math.max(18, math.ceil(im.GetTextLineHeightWithSpacing()))
  local height = im.GetTextLineHeightWithSpacing() * 2 + im.GetFrameHeightWithSpacing() + iconSize + 31
  local bg, button = style.background, style.button
  im.PushStyleVar1(im.StyleVar_ChildRounding, 8)
  im.PushStyleColor2(im.Col_ChildBg, im.ImVec4(bg[1], bg[2], bg[3], 1))
  local visible = im.BeginChild1('##' .. category, im.ImVec2(width, height), true)
  local clicked = false
  if visible then
    drawCategoryIcon(im, category, style.color, iconSize)
    centeredText(im, style.label, style.color)
    centeredText(im, tostring(count))
    im.PushStyleColor2(im.Col_Button, im.ImVec4(button[1], button[2], button[3], 1))
    clicked = actionButton(im, style.action, disabled, im.ImVec2(-1, 0))
    im.PopStyleColor()
  end
  im.EndChild()
  im.PopStyleColor()
  im.PopStyleVar()
  return clicked
end

local function drawPanel(im)
  local marks = queue.get()
  local path, name = currentVehiclePackage()
  local key = path and path:lower()
  local existing = key and marks and marks[key]
  local inWork = queue.inWorkFolder(path)
  local returnPath, originalKnown
  if inWork then returnPath, originalKnown = queue.returnDestination(path) end
  local removal, work, restores = 0, 0, 0
  local entries = {}
  for _, item in pairs(marks or {}) do
    if item.category == 'removal' then removal = removal + 1
    elseif item.category == 'work' then work = work + 1
    else restores = restores + 1 end
  end

  centeredText(im, 'Mod Marker')
  im.Separator()
  if not marks then
    centeredText(im, 'Could not read the marked mods.', muted)
  elseif path then
    centeredText(im, name)
    if inWork then
      centeredText(im, 'Already in the Needs work folder', workStyle.color)
      if originalKnown then
        centeredText(im, 'Original folder: ' .. returnPath:match('^/(.+)/[^/]+$'), muted)
      elseif returnPath then
        centeredText(im, 'Original folder unknown. You can move this ZIP to mods.', muted)
      else
        centeredText(im, 'Could not read the original folder.', muted)
      end
    end
    if existing then
      local style = categoryStyles[existing.category]
      centeredText(im, style.pending, style.color)
      if existing.failure then centeredText(im, existing.failure, muted) end
    end
    im.PushID1('CurrentPackage')
    currentFileKey = fileDetails(im, path, currentFileKey == key) and key or nil
    im.PopID()
  else
    currentFileKey = nil
    centeredText(im, 'Select a vehicle from a mod ZIP to mark it.', muted)
  end
  im.Spacing()

  local fullWidth = im.ImVec2(-1, 0)
  local cannotMark = not marks or not path or existing ~= nil
  local available = im.GetContentRegionAvail().x
  local gap = 18
  local sideBySide = available >= (im.CalcTextSize(workStyle.action).x + 38) * 2 + gap
  local cardWidth = sideBySide and math.floor((available - gap) * 0.5) or available
  if drawCategory(im, 'removal', removalStyle, removal, cannotMark, cardWidth) then mark(path, name, 'removal') end
  if sideBySide then im.SameLine(0, gap) end
  if drawCategory(im, 'work', workStyle, work, cannotMark or inWork, cardWidth) then mark(path, name, 'work') end
  im.Spacing()
  if inWork and returnPath then
    local label = originalKnown and 'Return to original folder on exit' or 'Move to mods on exit'
    if actionButton(im, label, cannotMark, fullWidth) then mark(path, name, 'restore') end
  end
  if actionButton(im, 'Undo current vehicle mark', not existing, fullWidth) then undo(key) end
  if restores > 0 then centeredText(im, string.format('Pending returns  %d', restores), workStyle.color) end
  centeredText(im, 'Changes apply when BeamNG closes normally.', muted)
  im.Spacing()
  if im.Button(expanded and 'Hide marked mods and shortcuts' or 'View marked mods and shortcuts', fullWidth) then
    expanded = not expanded
  end
  if expanded then
    for entryKey, item in pairs(marks or {}) do
      entries[#entries + 1] = {key = entryKey, mark = item}
    end
    table.sort(entries, function(a, b)
      local first, second = a.mark.name:lower(), b.mark.name:lower()
      if first == second then return a.key < b.key end
      return first < second
    end)
    drawList(im, entries)
  end
end

local function drawOverlay()
  local router = extensions.ui_router
  local entry = router and router.getCurrent()
  local camera = core_camera and core_camera.getActiveCamName(0)
  if not (entry and entry.request and entry.request.name == 'play')
      or (editor and editor.active) or not camera
      or camera == 'driver' or camera == 'unicycle' or camera:match('^occupant%.') then
    resetPopup = true
    return
  end

  local im = ui_imgui
  local viewport = im.GetMainViewport()
  if viewport.Size.x < 160 or viewport.Size.y < 120 then return end
  local buttonSize = math.max(38, math.ceil(im.GetTextLineHeightWithSpacing() + 16))
  local imageSize = im.ImVec2(buttonSize - 6, buttonSize - 6)
  local x = math.floor(viewport.Pos.x + (viewport.Size.x - buttonSize) * 0.5)
  local y = math.floor(viewport.Pos.y + 10)
  local flags = bit.bor(im.WindowFlags_NoDecoration, im.WindowFlags_NoMove,
    im.WindowFlags_NoSavedSettings, im.WindowFlags_NoBackground, im.WindowFlags_NoFocusOnAppearing)
  im.SetNextWindowPos(im.ImVec2(x, y), im.Cond_Always)
  im.SetNextWindowSize(im.ImVec2(buttonSize, buttonSize), im.Cond_Always)
  im.PushStyleVar2(im.StyleVar_WindowPadding, im.ImVec2(0, 0))
  im.PushStyleVar2(im.StyleVar_WindowMinSize, im.ImVec2(1, 1))
  local visible = im.Begin('##BeamNGModMarker', nil, flags)
  im.PopStyleVar(2)
  if visible then
    if not markerIcon then markerIcon = im.ImTextureHandler('/mod_info/MODMARKER/icon.png') end
    im.PushStyleVar2(im.StyleVar_FramePadding, im.ImVec2(3, 3))
    im.PushStyleVar1(im.StyleVar_FrameRounding, 6)
    im.PushStyleColor2(im.Col_Button, im.ImVec4(0.06, 0.07, 0.09, 0.66))
    local clicked
    if markerIcon and markerIcon:getSize().x > 0 then
      clicked = im.ImageButton('##ModMarkerIcon', markerIcon:getID(), imageSize)
    else
      clicked = im.Button('M##ModMarkerIcon', im.ImVec2(buttonSize, buttonSize))
    end
    im.PopStyleColor()
    im.PopStyleVar(2)
    if im.IsItemHovered() then im.SetTooltip('BeamNG Mod Marker') end
    if clicked then
      resetPopup = false
      expanded = false
      currentFileKey, expandedFileKey = nil, nil
      queue.reload()
      im.OpenPopup('MarkedMods')
    end
    if im.IsPopupOpen('MarkedMods') then
      local width = math.min(440, viewport.Size.x - 24)
      im.SetNextWindowPos(im.ImVec2(viewport.Pos.x + viewport.Size.x * 0.5, y + buttonSize + 6),
        im.Cond_Always, im.ImVec2(0.5, 0))
      im.SetNextWindowSizeConstraints(im.ImVec2(width, 0), im.ImVec2(width, viewport.Size.y - buttonSize - 32))
      if im.BeginPopup('MarkedMods', im.WindowFlags_NoSavedSettings) then
        if resetPopup then im.CloseCurrentPopup() else drawPanel(im) end
        im.EndPopup()
      end
    end
    resetPopup = false
  end
  im.End()
end

M.toggleCurrent = function() toggleCurrent('removal') end
M.toggleNeedsWork = function() toggleCurrent('work') end
M.onVehicleSpawned = function(id)
  if id == lastVehicleId then lastVehicleId = nil end
end
M.onUpdate = drawOverlay
M.onExit = queue.applyPending
return M
