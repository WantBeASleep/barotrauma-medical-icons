local busted = require("busted")
local assert = require("luassert")
local persistence = require("limanchel.medical_icons.persistence.persistence")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local filestore = require("limanchel.pkg.filestore.v0_1_0.filestore")

busted.describe("Нативное хранилище настроек", function()
   busted.it("оставляет стандартный профиль точному filestore", function()
      local store = persistence.new({ save_path = "C:/Profile/", default_save_path = "c:\\Profile", api = {} })
      assert.are.equal(filestore, store)
   end)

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
