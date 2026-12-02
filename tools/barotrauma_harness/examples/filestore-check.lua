-- Проверка C# I/O без изменений основного профиля игры; все пути внутри runtime harness.
-- selene: allow(undefined_variable)
local probe = assert(BT_HARNESS, "Нужен изолированный harness")
local filestore = require("limanchel.pkg.filestore.v0_1_0.filestore")
local errors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local services = require("limanchel.medical_icons.services.services")
local name = "Limanchel.Pkg.Filestore.V0_1_0.FileBackend"
assert(LuaUserData.IsRegistered(name), "C#-часть filestore не загружена")
local files = LuaUserData.CreateStatic(name)
local settings = LuaUserData.CreateStatic("Barotrauma.GameSettings")
local original_path = settings.CurrentConfig.SavePath
assert(type(original_path) == "string", "SavePath должен быть строкой")
local initial_root = files.GetFullPath(Game.SaveFolder)
assert(initial_root:gsub("\\", "/"):find("/barotrauma%-harness/"), "Профиль не изолирован")
local core
local function restore_path()
   local config = settings.CurrentConfig
   config.SavePath = original_path
   settings.SetCurrentConfig(config)
end
probe.on_cleanup(function()
   if core then
      core.controller:stop()
      core.painter:dispose()
   end
   restore_path()
end)
local results = {}
for _, path in ipairs({ original_path, files.GetFullPath("CustomSave"), "RelativeSave" }) do
   local config = settings.CurrentConfig
   config.SavePath = path
   settings.SetCurrentConfig(config)
   local root = files.GetFullPath(Game.SaveFolder)
   local key = "filestore-check/utf8.txt"
   local content = "Проверка UTF-8: ёж, иконка ⚕\r\nвторая строка\n"
   assert(filestore.save(key, "прежнее"))
   assert(filestore.save(key, content))
   assert(filestore.load(key) == content, "UTF-8 или замена файла повреждены")
   assert(not files.Exists(root .. "/" .. key .. ".filestore-tmp"), "Остался временный файл")
   files.Write(root .. "/" .. key, "ручная правка")
   assert(filestore.load(key) == "ручная правка", "load не видит ручную правку")
   assert(filestore.save(key, content))
   assert(filestore.save("filestore-check/empty.txt", ""))
   assert(filestore.load("filestore-check/empty.txt") == "", "Пустой текст потерян")
   local missing, missing_error = filestore.load("filestore-check/missing.txt")
   assert(missing == nil and errors.is(missing_error, filestore.errors.not_found), "Ожидался not_found")
   local failure_key = "filestore-check/write-failure.txt"
   assert(filestore.save(failure_key, "сохранить оригинал"))
   files.CreateDirectory(root .. "/" .. failure_key .. ".filestore-tmp")
   local saved, failure = filestore.save(failure_key, "не должно сохраниться")
   assert(saved == nil and errors.is(failure, filestore.errors.write_failed), "Ожидался write_failed")
   assert(
      filestore.load(failure_key) == "сохранить оригинал",
      "Ошибка записи повредила оригинал"
   )
   local legacy_key = "ModConfigs/medical-icons"
   local legacy_dir = root .. "/" .. legacy_key
   local legacy = "{\"version\":3,\"texturepack\":\"default\",\"overlaypacks\":[]}"
   assert(filestore.save(legacy_key .. "/settings.json", legacy))
   assert(filestore.save(legacy_key .. "/atlases/old.png", "старый атлас"))
   core = services.new("LocalMods/medical-icons")
   assert(files.Read(root .. "/ModFiles/medical-icons/settings.json") == legacy, "Конфиг не перенесён")
   -- Файл на месте прежней папки доказывает удаление всего каталога.
   files.Write(legacy_dir, "папка удалена")
   files.Delete(legacy_dir)
   local loaded, warning = core.controller:start()
   assert(not warning, warning and warning:error())
   assert(
      loaded.version == 3 and loaded.texturepack == "default" and #loaded.overlaypacks == 0,
      "Перенесённые настройки не загружены"
   )
   assert(core.controller:apply(loaded))
   local persisted = json.parse(files.Read(root .. "/ModFiles/medical-icons/settings.json"))
   assert(
      persisted.version == 3 and persisted.texturepack == loaded.texturepack,
      "Настройки не сохранены"
   )
   assert(core.controller:stop())
   core.painter:dispose()
   core = nil
   local removal_key = "filestore-remove-check"
   assert(filestore.save(removal_key .. "/nested/file.txt", "удалить"))
   assert(filestore.save(removal_key .. "/sibling.txt", "сохранить"))
   assert(filestore.remove(removal_key .. "/nested/file.txt"))
   assert(not files.Exists(root .. "/" .. removal_key .. "/nested/file.txt"), "Файл не удалён")
   assert(
      filestore.load(removal_key .. "/sibling.txt") == "сохранить",
      "Соседний файл изменён"
   )
   assert(filestore.remove(removal_key .. "/missing/deep/file.txt"))
   assert(filestore.remove(removal_key .. "/nested"))
   -- Повторное создание доказывает удаление пустого каталога.
   assert(filestore.save(removal_key .. "/nested", "теперь файл"))
   assert(filestore.save(removal_key .. "/deep/child/file.txt", "вложенное"))
   files.Write(root .. "/" .. removal_key .. "/deep/orphan.filestore-tmp", "временное")
   assert(filestore.remove(removal_key))
   -- Создание файла с тем же ключом доказывает удаление всего дерева.
   assert(filestore.save(removal_key, "теперь файл вместо дерева"))
   assert(
      filestore.load(removal_key) == "теперь файл вместо дерева",
      "Дерево не заменено файлом"
   )
   assert(filestore.remove(removal_key))
   assert(filestore.remove(removal_key))
   assert(not files.Exists(root .. "/" .. removal_key), "Остался удалённый файл")
   results[#results + 1] = {
      root = root,
      utf8 = true,
      replaced = true,
      write_failure = true,
      medical_icons = true,
      legacy_migrated = true,
      removed_file = true,
      removed_tree = true,
      removed_missing = true,
   }
end
restore_path()
assert(files.GetFullPath(Game.SaveFolder) == initial_root, "Профиль не восстановлен")
return { backend = name, profiles = results, restored = true }
