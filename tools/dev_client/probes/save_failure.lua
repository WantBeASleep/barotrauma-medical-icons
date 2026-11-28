-- Ошибка только на границе I/O; композиция, native apply и rollback исполняются реально.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
assert(app.started and not app.startup_warning, "Нужен успешно запущенный app")
local controller = app.services.controller
local errors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local accepted = controller:get_accepted()
local old_artifact = controller.artifact
local saved_text = File.Read(Game.SaveFolder .. "/ModFiles/medical-icons/settings.json")
local originals = {}
for _, entry in ipairs(controller.applicator.game.list_prefabs()) do
   if controller.applicator.original_sprites[entry.id] then
      local value = controller.applicator.game.read_sprites(entry)
      originals[entry.id] =
         { entry = entry, icon = value.icon and value.icon.path, world = value.world and value.world.path }
   end
end
app:open()
local target = accepted.texturepack == "default" and "vanilla" or "default"
app.window.tree:get("texturepack").SelectItem(target)
local original_save = app.services.settings.save
local called = false
app.services.settings.save = function()
   called = true
   return nil, errors.new("dev: искусственный отказ записи")
end
local ok, failure = pcall(function()
   local button = app.window.tree:get("apply")
   assert(button.OnClicked.Invoke(button, button.UserData))
end)
app.services.settings.save = original_save
assert(ok, tostring(failure))
assert(called, "Сценарий не дошёл до записи")
assert(
   controller:get_accepted().texturepack == accepted.texturepack,
   "Ошибка записи изменила accepted"
)
assert(controller.artifact == old_artifact, "Ошибка записи приняла новый artifact")
assert(
   File.Read(Game.SaveFolder .. "/ModFiles/medical-icons/settings.json") == saved_text,
   "Ошибка записи изменила файл"
)
local count = 0
for name, original in pairs(originals) do
   local current = controller.applicator.game.read_sprites(original.entry)
   assert((current.icon and current.icon.path) == original.icon, "Inventory rollback: " .. name)
   assert((current.world and current.world.path) == original.world, "World rollback: " .. name)
   count = count + 1
end
assert(count >= 34, "Не проверены все базовые prefabs")
local result = {
   save_failed = true,
   accepted_preserved = true,
   artifact_preserved = true,
   file_preserved = true,
   restored_prefabs = count,
   texturepack = accepted.texturepack,
}
File.Write("LocalMods/medical-icons/dev-save-failure.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_SAVE_FAILURE_OK " .. json.serialize(result))
