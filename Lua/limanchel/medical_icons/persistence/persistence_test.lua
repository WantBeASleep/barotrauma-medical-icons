local busted = require("busted")
local assert = require("luassert")
local persistence = require("limanchel.medical_icons.persistence.persistence")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local filestore = require("limanchel.pkg.filestore.v0_1_0.filestore")

-- selene: allow(global_usage)
busted.describe("Нативное хранилище настроек", function()
   local previous_game, previous_file
   busted.before_each(function()
      previous_game, previous_file = rawget(_G, "Game"), rawget(_G, "File")
   end)
   busted.after_each(function()
      _G.Game, _G.File = previous_game, previous_file
   end)

   busted.it(
      "сохраняет стандартный профиль в прежнем ModFiles через filestore",
      function()
         local files = { ["C:/Profile/ModFiles/medical-icons/settings.json"] = "прежние настройки" }
         _G.Game = { SaveFolder = "C:/Profile" }
         _G.File = {
            Exists = function(path)
               return files[path] ~= nil
            end,
            Read = function(path)
               return files[path]
            end,
            CreateDirectory = function()
               return true
            end,
            Write = function(path, text)
               files[path] = text
            end,
            Move = function(path, target)
               files[target], files[path] = files[path], nil
            end,
            Delete = function(path)
               files[path] = nil
            end,
         }
         local store = persistence.new({ save_path = "C:/Profile/", default_save_path = "c:\\Profile", api = {} })
         assert.are.equal(filestore.errors, store.errors)
         assert.are.equal("прежние настройки", store.load("medical-icons/settings.json"))
         assert.is_true(store.save("medical-icons/settings.json", "новые настройки"))
         assert.are.equal("новые настройки", files["C:/Profile/ModFiles/medical-icons/settings.json"])
         assert.is_nil(files["C:/Profile/medical-icons/settings.json"])
         assert.is_nil(files["C:/Profile/ModFiles/ModFiles/medical-icons/settings.json"])
         assert.is_nil(files["C:/Profile/ModFiles/medical-icons/settings.json.filestore-tmp"])
      end
   )

   busted.it("пишет выбранный custom profile без смены пути", function()
      local written
      local api = {
         Read = function()
            return nil
         end,
         WriteAtomic = function(path, text)
            written = { path, text }
            return true
         end,
      }
      local store = persistence.new({ save_path = "D:/Custom", default_save_path = "C:/Profile", api = api })
      local content, err = store.load("medical-icons/settings.json")
      assert.is_nil(content)
      assert.is_true(goerrors.is(err, store.errors.not_found))
      assert.is_true(store.save("medical-icons/settings.json", "{}"))
      assert.are.same({ "D:/Custom/ModFiles/medical-icons/settings.json", "{}" }, written)
   end)

   busted.it("возвращает ошибку записи и не сообщает успех", function()
      local store = persistence.new({
         save_path = "D:/Custom",
         default_save_path = "C:/Profile",
         api = {
            WriteAtomic = function()
               error("disk full")
            end,
         },
      })
      local ok, err = store.save("medical-icons/settings.json", "{}")
      assert.is_nil(ok)
      assert.matches("disk full", err:error(), 1, true)
   end)

   busted.it("читает первый существующий legacy файл без записи", function()
      local paths = {}
      local reader = persistence.legacy_reader({
         save_path = "D:/Custom",
         default_save_path = "C:/Profile",
         api = {
            Read = function(path)
               paths[#paths + 1] = path
               if #paths == 2 then
                  return "legacy"
               end
            end,
         },
      })
      assert.are.equal("legacy", reader())
      assert.are.same(
         { "D:/Custom/ModConfigs/medical-icons/settings.json", "C:/Profile/ModConfigs/medical-icons/settings.json" },
         paths
      )
   end)
end)
