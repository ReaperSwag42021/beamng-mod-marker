local M = {}
local jbeamIO = require('jbeam/io')
local queuePath = '/settings/modmarkeerder_queue.json'
local dismissalsPath = '/settings/modmarkeerder_dismissals.json'
local markSequence = 0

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
    message('Stap eerst in een auto.')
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
    message('Geen modpakket gevonden voor ' .. model .. '.')
    return
  end

  local queue = jsonReadFile(queuePath)
  if type(queue) ~= 'table' then
    if FS:fileExists(queuePath) then
      message('De lijst kon niet worden gelezen.')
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
    message('Opslaan mislukt.')
    return
  end
  local label = needsWork and 'Needs work/update' or 'Verwijderlijst'
  message(label .. (removing and ' - markering gewist: ' or ' - gemarkeerd: ') .. package)
end

M.toggleCurrent = toggleCurrent
M.toggleNeedsWork = function() toggleCurrent(true) end
return M