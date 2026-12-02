local persistence = {}
local filestore = require("limanchel.pkg.filestore.v0_1_0.filestore")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")

local function normalized(path)
   return path:gsub("\\", "/"):gsub("/+$", ""):lower()
end

local function file_key(key)
   assert(key == "medical-icons/settings.json", "неизвестный ключ настроек")
   return "ModFiles/" .. key
end

local function native_api()
   local name = "Limanchel.Pkg.Filestore.V0_1_0.FileBackend"
   assert(LuaUserData.IsRegistered(name), "Не загружена C#-часть filestore 0.1.0")
   return LuaUserData.CreateStatic(name)
end

local function protected(action)
   local ok, value = pcall(action)
   if not ok then
      return nil, goerrors.new(tostring(value))
   end
   return value
end

function persistence.new()
   local store = { errors = filestore.errors }
   function store.load(key)
      return filestore.load(file_key(key))
   end
   function store.save(key, text)
      return filestore.save(file_key(key), text)
   end
   return store
end

function persistence.migrate(options)
   local api = options.api or native_api()
   local roots = { options.save_path }
   if normalized(options.save_path) ~= normalized(options.default_save_path) then
      roots[#roots + 1] = options.default_save_path
   end
   local content, err = protected(function()
      for _, root in ipairs(roots) do
         local path = root .. "/ModConfigs/medical-icons/settings.json"
         if api.Exists(path) then
            return api.Read(path)
         end
      end
   end)
   if err then
      return nil, err
   end
   if content ~= nil then
      local saved, save_err = filestore.save(file_key("medical-icons/settings.json"), content)
      if not saved then
         return nil, save_err
      end
   end
   return protected(function()
      for _, root in ipairs(roots) do
         api.Remove(root .. "/ModConfigs/medical-icons")
      end
      return true
   end)
end

return persistence
