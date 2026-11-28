-- Ошибочная ссылка только в runtime metadata: startup обязан отказать до apply.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
if File.Exists("LocalMods/medical-icons/dev-bad-catalog.json") then
   File.Delete("LocalMods/medical-icons/dev-bad-catalog.json")
end
local files = LuaUserData.CreateStatic("MedicalIcons.V21.Files.TextFiles")
local path = "LocalMods/medical-icons/assets/overlaypacks/status_icons/item_overlays/default.json"
local original = assert(files.Read(path), "Нет metadata fixture")
local mappings = json.parse(original)
mappings[1].overlay = "__missing_fixture_overlay__"
local game = app.services.controller.applicator.game
local entries = game.list_prefabs()
app:stop()
local snapshots = {}
for _, entry in ipairs(entries) do
   local value = game.read_sprites(entry)
   snapshots[entry.id] = { icon = value.icon and value.icon.path, world = value.world and value.world.path }
end
assert(files.WriteAtomic(path, json.serialize(mappings)), "Не создана временная metadata")
local rejected, reason
local shell_button, shell_message = false, false
local checked, failure = pcall(function()
   app:start()
   rejected, reason = not app.ready, app.startup_error
   assert(
      rejected and app.started and reason,
      "Ошибочный каталог не оставил оболочку с ошибкой"
   )
   assert(
      GUI.PauseMenuOpen,
      "Для проверки оболочки сначала откройте настоящий Esc"
   )
   local before = #GUI.MessageBox.MessageBoxes
   local count = 0
   local button
   for child in GUI.PauseMenu.GetAllChildren() do
      if tostring(child.UserData) == "MedicalIconsMenuButton" then
         count = count + 1
         button = child
      end
   end
   assert(button and button.OnClicked.Invoke(button, button.UserData), "Кнопка оболочки отказала")
   shell_button = count == 1
   shell_message = #GUI.MessageBox.MessageBoxes == before + 1
   assert(shell_button and shell_message, "Ошибочный каталог скрыл вход/ошибку GUI")
   for _, entry in ipairs(entries) do
      local current = game.read_sprites(entry)
      assert((current.icon and current.icon.path) == snapshots[entry.id].icon, "Bad catalog изменил inventory")
      assert((current.world and current.world.path) == snapshots[entry.id].world, "Bad catalog изменил world")
   end
end)
assert(files.WriteAtomic(path, original), "Metadata не восстановлена")
if app.started then
   app:stop()
end
app:start()
assert(checked, tostring(failure))
assert(
   app.started and app.ready and not app.startup_error,
   "Повторный startup удержал ошибку ядра"
)
local result = {
   rejected = rejected,
   reason = reason,
   no_false_apply = true,
   metadata_restored = files.Read(path) == original,
   shell_button = shell_button,
   shell_message = shell_message,
   recovery_ready = app.ready,
   recovery_error_cleared = app.startup_error == nil,
}
File.Write("LocalMods/medical-icons/dev-bad-catalog.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_BAD_CATALOG_OK " .. json.serialize(result))
