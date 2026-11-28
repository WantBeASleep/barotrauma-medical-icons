-- Действительный startup модуля с неподдерживаемым полем; файл должен сохраниться побайтно.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local files = LuaUserData.CreateStatic("MedicalIcons.V21.Files.TextFiles")
local path = files.GetFullPath(Game.SaveFolder .. "/ModFiles/medical-icons/settings.json")
local original = assert(files.Read(path), "Сначала сохраните настройки")
local value = json.parse(original)
value.future_unknown_field = { preserve = "данные следующей версии" }
local unsupported = json.serialize(value)
app:stop()
assert(files.WriteAtomic(path, unsupported), "Не создана временная конфигурация")
local warning
local ok, failure = pcall(function()
   app:start()
   assert(app.started, "Startup app не завершён")
   warning =
      assert(app.startup_warning, "Неизвестное поле принято без предупреждения")
   assert(files.Read(path) == unsupported, "Startup перезаписал неизвестное поле")
end)
app:stop()
assert(files.WriteAtomic(path, original), "Не восстановлена исходная конфигурация")
app:start()
assert(ok, tostring(failure))
local result =
   { warning = warning:error(), unsupported_unchanged = true, original_restored = files.Read(path) == original }
File.Write("LocalMods/medical-icons/dev-unknown-fields.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_UNKNOWN_FIELDS_OK " .. json.serialize(result))
