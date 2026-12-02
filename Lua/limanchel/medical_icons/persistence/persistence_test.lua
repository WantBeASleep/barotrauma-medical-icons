local busted = require("busted")
local assert = require("luassert")
local persistence = require("limanchel.medical_icons.persistence.persistence")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local filestore = require("limanchel.pkg.filestore.v0_1_0.filestore")

-- selene: allow(global_usage)
busted.describe("Единое C# хранилище настроек", function()
   local previous_game, previous_file, previous_userdata
   local files, backend, paths, write_failure
   busted.before_each(function()
      previous_game, previous_file = rawget(_G, "Game"), rawget(_G, "File")
      previous_userdata = rawget(_G, "LuaUserData")
      files, paths, write_failure = {}, {}, nil
      backend = {
         Exists = function(path)
            return files[path] ~= nil
         end,
         Read = function(path)
            paths[#paths + 1] = path
            return files[path]
         end,
         CreateDirectory = function()
            return true
         end,
         Write = function(path, text)
            if write_failure then
               error(write_failure, 0)
            end
            files[path] = text
         end,
         Move = function(path, target)
            files[target], files[path] = files[path], nil
         end,
         Delete = function(path)
            files[path] = nil
         end,
         Remove = function(path)
            for name in pairs(files) do
               if name == path or name:sub(1, #path + 1) == path .. "/" then
                  files[name] = nil
               end
            end
         end,
      }
      _G.LuaUserData = {
         IsRegistered = function(name)
            return name == "Limanchel.Pkg.Filestore.V0_1_0.FileBackend"
         end,
         CreateStatic = function()
            return backend
         end,
      }
      _G.File = setmetatable({}, {
         __index = function()
            error("Lua File использовать нельзя", 0)
         end,
      })
   end)
   busted.after_each(function()
      _G.Game, _G.File, _G.LuaUserData = previous_game, previous_file, previous_userdata
   end)

   for _, root in ipairs({ "C:/Profile", "D:/Custom", "RelativeSave" }) do
      busted.it("читает и сохраняет через filestore в " .. root, function()
         _G.Game = { SaveFolder = root }
         local path = root .. "/ModFiles/medical-icons/settings.json"
         files[path] = "прежние настройки"
         local store = persistence.new()
         assert.are.equal(filestore.errors, store.errors)
         assert.are.equal("прежние настройки", store.load("medical-icons/settings.json"))
         assert.is_true(store.save("medical-icons/settings.json", "новые настройки"))
         assert.are.equal("новые настройки", files[path])
         assert.is_nil(files[root .. "/medical-icons/settings.json"])
         assert.is_nil(files[root .. "/ModFiles/ModFiles/medical-icons/settings.json"])
         assert.is_nil(files[path .. ".filestore-tmp"])
      end)
   end

   busted.it(
      "возвращает write_failed и сохраняет прежний файл при отказе C#",
      function()
         _G.Game = { SaveFolder = "D:/Custom" }
         local path = "D:/Custom/ModFiles/medical-icons/settings.json"
         files[path] = "прежние настройки"
         write_failure = "disk full"
         local store = persistence.new()
         local ok, err = store.save("medical-icons/settings.json", "новые настройки")
         assert.is_nil(ok)
         assert.is_true(goerrors.is(err, store.errors.write_failed))
         assert.matches("disk full", err:error(), 1, true)
         assert.are.equal("прежние настройки", files[path])
      end
   )

   busted.it(
      "переносит конфиг и удаляет всё старое дерево при запуске",
      function()
         _G.Game = { SaveFolder = "D:/Custom" }
         local path = "C:/Profile/ModConfigs/medical-icons/settings.json"
         files[path] = "legacy"
         files["C:/Profile/ModConfigs/medical-icons/atlases/old.png"] = "atlas"
         files["C:/Profile/ModConfigs/medical-icons/orphan.filestore-tmp"] = "temp"
         files["C:/Profile/ModConfigs/other-mod/settings.json"] = "other"
         assert.is_true(
            persistence.migrate({ save_path = "D:/Custom", default_save_path = "C:/Profile", api = backend })
         )
         assert.are.same({ path }, paths)
         assert.are.same({
            ["D:/Custom/ModFiles/medical-icons/settings.json"] = "legacy",
            ["C:/Profile/ModConfigs/other-mod/settings.json"] = "other",
         }, files)
         assert.is_true(
            persistence.migrate({ save_path = "D:/Custom", default_save_path = "C:/Profile", api = backend })
         )
         assert.are.equal("legacy", files["D:/Custom/ModFiles/medical-icons/settings.json"])
      end
   )

   busted.it("не создаёт конфиг без старой папки", function()
      _G.Game = { SaveFolder = "D:/Custom" }
      assert.is_true(persistence.migrate({ save_path = "D:/Custom", default_save_path = "C:/Profile", api = backend }))
      assert.are.same({}, files)
   end)
end)
