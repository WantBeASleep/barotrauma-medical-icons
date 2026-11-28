-- Ошибочная ссылка только в runtime metadata: startup обязан отказать до apply.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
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
local checked, failure = pcall(function()
   local started, err = pcall(app.start, app)
   rejected, reason = not started, tostring(err)
   assert(rejected and not app.started, "Ошибочный каталог дал успешный startup")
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
local result =
   { rejected = rejected, reason = reason, no_false_apply = true, metadata_restored = files.Read(path) == original }
File.Write("LocalMods/medical-icons/dev-bad-catalog.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_BAD_CATALOG_OK " .. json.serialize(result))
