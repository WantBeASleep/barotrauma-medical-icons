-- C# файловый примитив проверяется вне DefaultSaveFolder, но внутри собственного runtime.
local root = assert(MEDICAL_ICONS_DEV_RUNTIME, "Нужен request probe из dev_client CLI")
assert(root:lower():match("/temp/medical%-icons%-dev21$"), "Неверный корень стенда")
local persistence = require("limanchel.medical_icons.persistence.persistence")
local options = { save_path = root .. "/CustomSave", default_save_path = Game.SaveFolder }
local store = persistence.new(options)
local key = "medical-icons/settings.json"
local first = "{\"text\":\"Проверка UTF-8: ёж, иконка ⚕\"}"
local second = "{\"text\":\"Замена UTF-8: новая строка\"}"
assert(store.save(key, first))
assert(store.load(key) == first, "Первое чтение UTF-8 отличается")
assert(store.save(key, second))
assert(store.load(key) == second, "Замена UTF-8 отличается")
assert(
   LuaUserData.IsRegistered("MedicalIcons.V21.Files.TextFiles"),
   "C# bridge не экспортировал TextFiles"
)
local files = LuaUserData.CreateStatic("MedicalIcons.V21.Files.TextFiles")
local legacy_path = options.save_path .. "/ModConfigs/medical-icons/settings.json"
local legacy =
   "{\"version\":3,\"texturepack\":\"default\",\"overlaypacks\":[{\"name\":\"status_icons\",\"x\":-12,\"y\":90,\"scale\":1}]}"
assert(files.WriteAtomic(legacy_path, legacy))
local reader = persistence.legacy_reader(options)
assert(reader() == legacy, "Legacy reader изменил данные")
assert(store.save(key, second))
assert(files.Read(legacy_path) == legacy, "Запись нового файла перезаписала legacy")
local result = {
   utf8 = true,
   replaced = true,
   legacy_unchanged = true,
   save_path = options.save_path,
   path = options.save_path .. "/ModFiles/medical-icons/settings.json",
}
File.Write("LocalMods/medical-icons/dev-custom-save.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_CUSTOM_SAVE_OK " .. json.serialize(result))
