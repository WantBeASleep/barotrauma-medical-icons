local busted = require("busted")
local assert = require("luassert")

-- Подмена глобального API повторяет окружение LuaCs; after_each восстанавливает исходные значения.
-- selene: allow(global_usage)
busted.describe("Холодный клиентский конвейер", function()
   local cleanup
   busted.after_each(function()
      if cleanup then
         cleanup()
      end
   end)
   for _, migrate in ipairs({ false, true }) do
      busted.it(
         "запускает клиентский конвейер с миграцией=" .. tostring(migrate),
         function()
            local names = { "Game", "File", "LuaUserData", "json", "Color", "GUI", "Hook" }
            local saved = {}
            for _, name in ipairs(names) do
               saved[name] = _G[name]
            end
            local logger_name = "limanchel.pkg.logger.v0_1_0.logger"
            local saved_logger = package.loaded[logger_name]
            cleanup = function()
               for _, name in ipairs(names) do
                  _G[name] = saved[name]
               end
               package.loaded[logger_name] = saved_logger
            end
            _G.Color = {}
            package.loaded[logger_name] = nil
            local metadata = {
               item = "medicine",
               texture = "ampoule",
               icon_x = 0,
               icon_y = 0,
               icon_width = 64,
               icon_height = 64,
               sprite_x = 0,
               sprite_y = 0,
               sprite_width = 12,
               sprite_height = 20,
            }
            local documents = {
               ["/mod/assets/texturepacks/index.json"] = { "default" },
               ["/mod/assets/overlaypacks/index.json"] = {},
               ["/mod/assets/texturepacks/default/item_atlas.json"] = { metadata },
            }
            local composed, written, normalizations = {}, {}, {}
            local function absolute(path)
               return path:gsub("^RelativeSave", "D:/Game/RelativeSave")
            end
            local text_files = {
               GetFullPath = function(path)
                  normalizations[#normalizations + 1] = path
                  return path == "RelativeSave" and "D:/Game/RelativeSave" or path
               end,
               Exists = function(path)
                  return written[absolute(path)] ~= nil
               end,
               Read = function(path)
                  return written[absolute(path)]
               end,
               CreateDirectory = function()
                  return true
               end,
               Write = function(path, content)
                  written[absolute(path)] = content
               end,
               Move = function(path, target)
                  path, target = absolute(path), absolute(target)
                  written[target], written[path] = written[path], nil
               end,
               Delete = function(path)
                  written[absolute(path)] = nil
               end,
            }
            text_files.Remove = function(path)
               for name in pairs(written) do
                  if name:sub(1, #path + 1) == path .. "/" then
                     written[name] = nil
                  end
               end
            end
            local legacy = "legacy settings"
            if migrate then
               documents[legacy] = { version = 3, texturepack = "default", overlaypacks = {} }
               written["D:/Game/RelativeSave/ModConfigs/medical-icons/settings.json"] = legacy
               written["D:/Game/RelativeSave/ModConfigs/medical-icons/atlases/old.png"] = "old atlas"
            end
            local backend = {
               Fingerprint = function()
                  return "fingerprint"
               end,
               Exists = function()
                  return false
               end,
               Compose = function(_, path)
                  if not path:match("^%a:/") then
                     error("Нужен абсолютный выходной путь PNG")
                  end
                  composed[#composed + 1] = path
                  return true
               end,
               GetImageDimensions = function()
                  return "dimensions"
               end,
               CreatePreviewRenderer = function()
                  return {}
               end,
            }
            local types = {
               ["Limanchel.Pkg.Filestore.V0_1_0.FileBackend"] = text_files,
               ["MedicalIcons.V21.Images.ImageBackend"] = backend,
               ["MedicalIcons.V21.Platform.ClientPlatform"] = { DefaultSaveFolder = "C:/Profile" },
               ["Barotrauma.ItemPrefab"] = { Prefabs = function() end },
               ["Barotrauma.Item"] = { ItemList = function() end },
            }
            _G.LuaUserData = {
               RegisterType = function() end,
               CreateStatic = function(name)
                  return types[name] or {}
               end,
               IsRegistered = function()
                  return true
               end,
               MakeMethodAccessible = function() end,
               MakeFieldAccessible = function() end,
            }
            _G.File = {
               Exists = function(path)
                  return documents[path] ~= nil
               end,
               Read = function(path)
                  return path
               end,
            }
            _G.Game = { SaveFolder = "RelativeSave" }
            _G.GUI = {}
            _G.json = {
               parse = function(text)
                  return text == "dimensions" and { width = 64, height = 64 } or documents[text]
               end,
               serialize = function()
                  return "encoded"
               end,
            }
            _G.Hook = { Add = function() end, Remove = function() end }
            local services = require("limanchel.medical_icons.services.services").new("/mod")
            assert.are.equal(
               migrate and legacy or nil,
               written["D:/Game/RelativeSave/ModFiles/medical-icons/settings.json"]
            )
            assert.is_nil(written["D:/Game/RelativeSave/ModConfigs/medical-icons/settings.json"])
            assert.is_nil(written["D:/Game/RelativeSave/ModConfigs/medical-icons/atlases/old.png"])
            local loaded, warning = services.controller:start()
            assert.is_nil(warning, warning and warning:error())
            assert.are.equal("default", loaded.texturepack)
            assert.is_true(services.controller:apply(loaded))
            assert.are.same({
               "D:/Game/RelativeSave/ModFiles/medical-icons/atlases/fingerprint.png",
               "D:/Game/RelativeSave/ModFiles/medical-icons/atlases/fingerprint.png",
            }, composed)
            assert.are.equal("encoded", written["D:/Game/RelativeSave/ModFiles/medical-icons/settings.json"])
            assert.are.equal("RelativeSave", normalizations[1])
            assert.is_true(services.controller:stop())
         end
      )
   end
end)
