local M = {}
local queuePath = '/settings/mod_marker_pending.json'
local workFolder = '/mods/needs-work/'
local marks

local function normalize(path)
  return type(path) == 'string' and path:gsub('\\', '/') or ''
end

local function userRoot()
  return normalize(FS:getUserPath()):gsub('/+$', '')
end

local function isModPath(path)
  if type(path) ~= 'string' or not path:lower():match('^/mods/.+%.zip$')
      or path:find('[%c:*?"<>|\\]') or path:find('//', 1, true) then
    return false
  end
  for segment in path:gmatch('[^/]+') do
    if segment:match('[. ]$') then return false end
  end
  return path:match('[^/]+$'):lower() ~= 'modmarkeerder_beamng.zip'
end

function M.archiveForFile(filename)
  if type(filename) ~= 'string' or not FS:fileExists(filename) then return end
  local root = userRoot()
  local real = normalize(FS:getFileRealPath(filename))
  if root == '' or real:sub(1, #root + 1):lower() ~= root:lower() .. '/' then return end
  local path = real:sub(#root + 1)
  local zipEnd = path:lower():find('%.zip/')
  path = zipEnd and path:sub(1, zipEnd + 3) or path
  if isModPath(path) then return path end
end

local function signature(path)
  if not isModPath(path) or not FS:fileExists(path) or FS:directoryExists(path) then return end
  local root = userRoot()
  local real = normalize(FS:getFileRealPath(path))
  if root == '' or real:lower() ~= (root .. path):lower() then return end
  local stat = FS:stat(path)
  if not stat or stat.filetype ~= 'file' or type(stat.filesize) ~= 'number' or not stat.modtime then return end
  return string.format('%d|%s|%s', stat.filesize, tostring(stat.modtime), tostring(stat.createtime))
end

function M.inWorkFolder(path)
  return path:sub(1, #workFolder):lower() == workFolder
end

function M.get()
  if marks then return marks end
  if not FS:fileExists(queuePath) then
    marks = {}
    return marks
  end
  local data = jsonReadFile(queuePath)
  if type(data) ~= 'table' or data.version ~= 1 or type(data.marks) ~= 'table' then return end
  for key, mark in pairs(data.marks) do
    if type(mark) ~= 'table' or not isModPath(mark.path) or key ~= mark.path:lower()
        or type(mark.name) ~= 'string' or type(mark.signature) ~= 'string'
        or (mark.category ~= 'removal' and mark.category ~= 'work')
        or (mark.failure ~= nil and type(mark.failure) ~= 'string') then
      return
    end
  end
  marks = data.marks
  return marks
end

function M.reload()
  marks = nil
  return M.get()
end

local function save(updated)
  if not jsonWriteFile(queuePath, {version = 1, marks = updated}, true, nil, true) then
    return false, 'Could not save your marks.'
  end
  marks = updated
  return true
end

function M.mark(path, name, category)
  local current = M.reload()
  if not current then return false, 'Could not read the marked mods.' end
  if not isModPath(path) then return false, 'No supported vehicle ZIP is selected.' end
  if category ~= 'removal' and category ~= 'work' then return false, 'Unknown mark type.' end
  local key = path:lower()
  if current[key] then return false, 'Undo the existing mark first.' end
  if category == 'work' and M.inWorkFolder(path) then return false, 'This package is already in mods/needs-work.' end
  local fingerprint = signature(path)
  if not fingerprint then return false, 'Could not verify the mod package.' end
  local updated = shallowcopy(current)
  updated[key] = {path = path, name = tostring(name or path), category = category, signature = fingerprint}
  return save(updated)
end

function M.undo(key)
  local current = M.reload()
  if not current or not current[key] then return false, 'This package has no pending mark.' end
  local updated = shallowcopy(current)
  updated[key] = nil
  return save(updated)
end

local function apply(mark)
  local path = mark.path
  if not FS:fileExists(path) then
    if FS:directoryExists(path) then return false, 'The path is now a folder.' end
    return true
  end
  if signature(path) ~= mark.signature then return false, 'The ZIP changed since it was marked. Undo and mark it again.' end

  local destination
  if mark.category == 'work' then
    if M.inWorkFolder(path) then return true end
    destination = workFolder .. path:match('[^/]+$')
    if FS:fileExists(destination) or FS:directoryExists(destination) then
      return false, 'A package with that name already exists in mods/needs-work.'
    end
    if not FS:directoryExists(workFolder) then FS:directoryCreate(workFolder, true) end
    if not FS:directoryExists(workFolder) then return false, 'Could not create mods/needs-work.' end
  end

  if FS:isMounted(path) and not FS:unmount(path) then return false, 'BeamNG could not release the ZIP.' end
  if destination then
    if FS:renameFile(path, destination) ~= 0 then return false, 'Could not move the ZIP.' end
    return true
  end
  if FS:removeFile(path) ~= 0 then return false, 'Could not delete the ZIP.' end
  return true
end

function M.applyPending()
  local current = M.reload()
  if not current or not next(current) then return end
  local remaining = {}
  for key, mark in pairs(current) do
    local called, applied, failure = pcall(apply, mark)
    if not called or not applied then
      failure = called and failure or ('File operation failed: ' .. tostring(applied))
      local pending = shallowcopy(mark)
      pending.failure = failure
      remaining[key] = pending
      log('W', 'modMarker', mark.path .. ': ' .. failure)
    end
  end
  local ok, failure = save(remaining)
  if not ok then log('E', 'modMarker', failure) end
end

return M
