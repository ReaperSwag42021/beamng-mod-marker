local M = {}
local jbeamIO = require('jbeam/io')
local queuePath = '/settings/modmarkeerder_queue.json'
local dismissalsPath = '/settings/modmarkeerder_dismissals.json'
local preferencesPath = '/settings/modmarkeerder_preferences.json'
local markSequence = 0
local showShortcuts = true
local preferenceTimer = 0
local shortcutHint
local markerIcon
local resetPopup = false
local countTimer = 0
local removalCount, workCount

local function refreshShortcuts()
  local controls = {}
  for _, device in ipairs(core_input_bindings and core_input_bindings.bindings or {}) do
    if device.devname:match('^keyboard') then
      for _, binding in ipairs(device.contents.bindings) do
        if not binding.unused then
          controls[binding.action] = controls[binding.action] or binding.control
        end
      end
    end
  end

  local function label(action)
    local control = controls[action]
    return control and control:upper():gsub('%s+', '+') or 'Unbound'
  end

  shortcutHint = label('modmarkeerder_toggle') .. '  Mark for removal   |   '
    .. label('modmarkeerder_needs_work') .. '  Needs update'
end

local function drawShortcutHint(im, x, y, size)
  local draw = im.GetForegroundDrawList1()
  im.ImDrawList_AddRectFilled(draw, im.ImVec2(x - 9, y - 4),
    im.ImVec2(x + size.x + 9, y + size.y + 4), im.GetColorU322(im.ImVec4(0.06, 0.07, 0.09, 0.66)), 5)
  im.ImDrawList_AddText1(draw, im.ImVec2(x, y), im.GetColorU322(im.ImVec4(0.91, 0.93, 0.96, 0.86)), shortcutHint)
end

local function nextMarkId()
  markSequence = markSequence + 1
  return string.format('%d:%0.9f:%d', os.time(), os.clock(), markSequence)
end

local function message(text)
  ui_message('Mod Marker: ' .. text, 5, 'modmarkeerder')
end

local function findPackage(filename)
  if type(filename) ~= 'string' or not FS:fileExists(filename) then return end
  local real = FS:getFileRealPath(filename)
  if type(real) ~= 'string' or real == '' then return end

  local userRoot = FS:getUserPath():gsub('\\', '/'):gsub('/+$', '') .. '/'
  real = real:gsub('\\', '/')
  if real:sub(1, #userRoot):lower() ~= userRoot:lower() then return end
  local relative = real:sub(#userRoot + 1)
  local lower = relative:lower()
  local zipEnd = lower:find('%.zip/')
  if zipEnd and lower:sub(1, 5) == 'mods/' then
    return relative:sub(1, zipEnd + 3)
  end
  if lower:sub(1, 5) == 'mods/' and lower:sub(-4) == '.zip' then return relative end
  local _, mod = core_modmanager.getModForFilename(filename)
  if mod and mod.fullpath then return mod.fullpath:gsub('^/+', '') end
  return relative:match('^(mods/unpacked/[^/]+)')
end

local function toggleCurrent(needsWork)
  local vehicle = be:getPlayerVehicle(0)
  if not vehicle then
    message('Get into a vehicle first.')
    return
  end

  local model = vehicle:getJBeamFilename()
  local data = core_vehicle_manager.getVehicleData(vehicle:getID())
  local rootJbeam
  if data and data.ioCtx and data.mainPartName then
    local ok, _, filename = pcall(jbeamIO.getPart, data.ioCtx, data.mainPartName)
    if ok then rootJbeam = filename end
  end
  local config = data and data.config and data.config.partConfigFilename
  local package = findPackage(rootJbeam)
    or findPackage('/vehicles/' .. model .. '/info.json')
    or findPackage(config)
  if not package then
    message('No mod package found for ' .. model .. '.')
    return
  end

  local queue = jsonReadFile(queuePath)
  if type(queue) ~= 'table' then
    if FS:fileExists(queuePath) then
      message('Could not read the marked mods.')
      return
    end
    queue = {}
  end

  local key = package:lower()
  if needsWork then
    key = 'work:' .. key .. '|' .. tostring(config or model):lower()
  end
  local current = queue[key]
  local dismissals = FS:fileExists(dismissalsPath) and jsonReadFile(dismissalsPath) or {}
  local dismissed = current and type(dismissals) == 'table' and dismissals[key] == (current.markId or '')
  local removing = current ~= nil and not dismissed
  if removing then
    queue[key] = nil
  else
    local info = core_vehicles.getModel(model)
    local modelInfo = info and info.model
    local name = modelInfo and modelInfo.Name or model
    queue[key] = {name = name, model = model, package = package, config = config, category = needsWork and 'work' or 'removal', markId = nextMarkId()}
  end
  jsonWriteFile(queuePath, queue, true)
  local saved = jsonReadFile(queuePath)
  if type(saved) ~= 'table' or (saved[key] == nil) ~= removing then
    message('Could not save the mark.')
    return
  end
  local label = needsWork and 'Needs work/update' or 'Removal list'
  message(label .. (removing and ' - unmarked: ' or ' - marked: ') .. package)
  countTimer = 0
end

local function readMarkMap(path)
  if not FS:fileExists(path) then return {} end
  local data = jsonReadFile(path)
  if type(data) == 'table' then return data end
end

local function refreshMarkCounts()
  local queue = readMarkMap(queuePath)
  local dismissals = readMarkMap(dismissalsPath)
  if not queue or not dismissals then
    removalCount, workCount = nil, nil
    return
  end

  removalCount, workCount = 0, 0
  for key, mark in pairs(queue) do
    if type(mark) == 'table' and type(mark.package) == 'string' and mark.package ~= ''
        and dismissals[key] ~= (mark.markId or '') then
      if mark.category == 'work' then
        workCount = workCount + 1
      else
        removalCount = removalCount + 1
      end
    end
  end
end

local function drawMarkerButton(im, x, y, buttonSize, dtReal)
  local popupId = 'MarkedMods'
  local iconSize = buttonSize - 6
  local markerFlags = bit.bor(im.WindowFlags_NoDecoration, im.WindowFlags_NoMove,
    im.WindowFlags_NoSavedSettings, im.WindowFlags_NoBackground, im.WindowFlags_NoFocusOnAppearing)
  im.SetNextWindowPos(im.ImVec2(x, y), im.Cond_Always)
  im.SetNextWindowSize(im.ImVec2(buttonSize, buttonSize), im.Cond_Always)
  im.PushStyleVar2(im.StyleVar_WindowPadding, im.ImVec2(0, 0))
  im.PushStyleVar2(im.StyleVar_WindowMinSize, im.ImVec2(1, 1))
  local visible = im.Begin('##BeamNGModMarker', nil, markerFlags)
  im.PopStyleVar(2)
  if visible then
    if not markerIcon then markerIcon = im.ImTextureHandler('/mod_info/MODMARKER/icon.png') end
    im.PushStyleVar2(im.StyleVar_FramePadding, im.ImVec2(3, 3))
    im.PushStyleVar1(im.StyleVar_FrameRounding, 5)
    im.PushStyleColor2(im.Col_Button, im.ImVec4(0.06, 0.07, 0.09, 0.66))
    local clicked
    if markerIcon and markerIcon:getSize().x > 0 then
      clicked = im.ImageButton('##ModMarkerIcon', markerIcon:getID(), im.ImVec2(iconSize, iconSize))
    else
      clicked = im.Button('M##ModMarkerIcon', im.ImVec2(buttonSize, buttonSize))
    end
    im.PopStyleColor()
    im.PopStyleVar(2)
    if im.IsItemHovered() then im.SetTooltip('BeamNG Mod Marker') end
    if clicked then
      resetPopup = false
      countTimer = 0
      im.OpenPopup(popupId)
      im.SetNextWindowPos(im.ImVec2(x, y + buttonSize + 6), im.Cond_Appearing)
    end
    if im.BeginPopup(popupId) then
      if resetPopup then
        im.CloseCurrentPopup()
      else
        countTimer = countTimer - dtReal
        if countTimer <= 0 then
          refreshMarkCounts()
          countTimer = 1
        end
        im.TextUnformatted('Marked mods')
        im.Separator()
        if removalCount then
          im.TextUnformatted(string.format('Marked for removal  %d', removalCount))
          im.TextUnformatted(string.format('Needs work or update  %d', workCount))
        else
          im.TextUnformatted('Counts unavailable')
        end
        im.Spacing()
        if im.Button('Toggle removal mark', im.ImVec2(-1, 0)) then toggleCurrent(false) end
        if im.Button('Toggle needs work mark', im.ImVec2(-1, 0)) then toggleCurrent(true) end
      end
      im.EndPopup()
    end
    resetPopup = false
  end
  im.End()
end

local function drawOverlay(dtReal)
  local router = extensions.ui_router
  local entry = router and router.getCurrent()
  if not (entry and entry.request and entry.request.name == 'play')
      or (editor and editor.active) or not be:getPlayerVehicle(0) then
    resetPopup = true
    return
  end

  preferenceTimer = preferenceTimer - dtReal
  if preferenceTimer <= 0 then
    preferenceTimer = 1
    if FS:fileExists(preferencesPath) then
      local preferences = jsonReadFile(preferencesPath)
      if type(preferences) == 'table' then showShortcuts = preferences.showShortcuts ~= false end
    else
      showShortcuts = true
    end
  end

  local camName = core_camera and core_camera.getActiveCamName(0)
  local showIcon = camName and camName ~= 'driver' and camName ~= 'unicycle' and not camName:match('^occupant%.')
  if not showIcon then resetPopup = true end
  if not showIcon and not showShortcuts then return end
  if not shortcutHint then refreshShortcuts() end

  local im = ui_imgui
  local viewport = im.GetMainViewport()
  local size = im.CalcTextSize(shortcutHint)
  local buttonSize = math.max(24, math.ceil(size.y + 8))
  local showHint = showShortcuts and viewport.Size.x >= size.x + (showIcon and 104 or 24)
  local x = math.floor(viewport.Pos.x + (viewport.Size.x - size.x) * 0.5)
  local y = math.floor(viewport.Pos.y + 14)
  if showHint then drawShortcutHint(im, x, y, size) end
  if showIcon then
    local buttonX = showHint and (x - buttonSize - 15) or math.floor(viewport.Pos.x + (viewport.Size.x - buttonSize) * 0.5)
    drawMarkerButton(im, buttonX, y - 4, buttonSize, dtReal)
  end
end

M.toggleCurrent = toggleCurrent
M.toggleNeedsWork = function() toggleCurrent(true) end
M.onInputBindingsChanged = refreshShortcuts
M.onUpdate = drawOverlay
return M
