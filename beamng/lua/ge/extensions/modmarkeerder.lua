local M = {}
local jbeamIO = require('jbeam/io')
local queue = require('modMarker/queue')
local markerIcon
local resetPopup = false
local expanded = false
local lastVehicleId, lastVehicleData, currentPath, currentName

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
  announce(ok, failure, category == 'removal' and 'Marked for deletion on exit.' or 'Marked to move on exit.')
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

local function drawList(im, entries)
  im.Separator()
  if #entries == 0 then
    im.TextUnformatted('No pending marks.')
  else
    im.BeginChild1('##MarkedPackages', im.ImVec2(-1, math.min(245, #entries * 64 + 12)), true)
    for _, entry in ipairs(entries) do
      local item = entry.mark
      im.PushID1(entry.key)
      im.TextWrapped('%s', item.name)
      im.SameLine()
      if im.SmallButton('Undo') then undo(entry.key) end
      im.TextWrapped('%s', item.path:sub(2))
      im.TextDisabled('%s', item.category == 'removal' and 'Delete on exit' or 'Move on exit')
      if item.failure then im.TextWrapped('%s', item.failure) end
      im.Separator()
      im.PopID()
    end
    im.EndChild()
  end
  im.Spacing()
  im.TextUnformatted('Keyboard shortcuts')
  im.TextUnformatted(keyboardBinding('modmarkeerder_toggle') .. '  Mark or undo deletion')
  im.TextUnformatted(keyboardBinding('modmarkeerder_needs_work') .. '  Mark or undo needs work')
end

local function actionButton(im, label, disabled, size)
  im.BeginDisabled(disabled)
  local clicked = im.Button(label, size)
  im.EndDisabled()
  return not disabled and clicked
end

local function drawPanel(im)
  local marks = queue.get()
  local path, name = currentVehiclePackage()
  local key = path and path:lower()
  local existing = key and marks and marks[key]
  local removal, work = 0, 0
  local entries = {}
  for _, item in pairs(marks or {}) do
    if item.category == 'removal' then removal = removal + 1 else work = work + 1 end
  end

  im.TextUnformatted('Mod Marker')
  im.TextUnformatted(string.format('For deletion  %d    |    Needs work  %d', removal, work))
  im.Separator()
  if not marks then
    im.TextWrapped('%s', 'Could not read the marked mods.')
  elseif path then
    im.TextWrapped('%s', name)
    im.TextWrapped('%s', path:sub(2))
    if existing then
      im.TextDisabled('%s', existing.category == 'removal' and 'Marked for deletion' or 'Marked as needing work')
    end
  else
    im.TextDisabled('%s', 'Select a vehicle from a mod ZIP to mark it.')
  end
  im.Spacing()

  local fullWidth = im.ImVec2(-1, 0)
  local cannotMark = not marks or not path or existing ~= nil
  if actionButton(im, 'Mark for deletion', cannotMark, fullWidth) then mark(path, name, 'removal') end
  if actionButton(im, 'Mark as needing work', cannotMark or queue.inWorkFolder(path), fullWidth) then mark(path, name, 'work') end
  if actionButton(im, 'Undo current vehicle mark', not existing, fullWidth) then undo(key) end
  im.TextDisabled('%s', 'Changes apply when BeamNG closes normally.')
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
      queue.reload()
      im.OpenPopup('MarkedMods')
    end
    if im.IsPopupOpen('MarkedMods') then
      local width = math.min(390, viewport.Size.x - 24)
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
