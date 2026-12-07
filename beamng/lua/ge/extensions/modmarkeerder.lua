local M = {}
local jbeamIO = require('jbeam/io')
local queuePath = '/settings/modmarkeerder_queue.json'
local dismissalsPath = '/settings/modmarkeerder_dismissals.json'
local preferencesPath = '/settings/modmarkeerder_preferences.json'
local markSequence = 0
local showShortcuts = true
local preferenceTimer = 0
local shortcutHint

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

local function drawShortcuts(dtReal)
  local router = extensions.ui_router
  local entry = router and router.getCurrent()
  if not (entry and entry.request and entry.request.name == 'play') then return end
  if (editor and editor.active) or not be:getPlayerVehicle(0) then return end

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
  if not showShortcuts then return end
  if not shortcutHint then refreshShortcuts() end

  local im = ui_imgui
  local viewport = im.GetMainViewport()
  local size = im.CalcTextSize(shortcutHint)
  if viewport.Size.x < size.x + 24 then return end
  local x = math.floor(viewport.Pos.x + (viewport.Size.x - size.x) * 0.5)
  local y = math.floor(viewport.Pos.y + 14)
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
  ui_message('Modmarkeerder: ' .. text, 5, 'modmarkeerder')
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
end

M.toggleCurrent = toggleCurrent
M.toggleNeedsWork = function() toggleCurrent(true) end
M.onInputBindingsChanged = refreshShortcuts
M.onUpdate = drawShortcuts
return M
