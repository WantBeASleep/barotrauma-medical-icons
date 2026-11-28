-- Проверить живые Item.Sprite и добавить группы/варианты для переключения паков.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local controller = app.services.controller
local game = controller.applicator.game
local desired = controller:get_accepted()
desired.texturepack = "default"
local ok, err = controller:apply(desired)
assert(ok, err and err:error())
if GUI.PauseMenuOpen then
   GUI.TogglePauseMenu()
end
local entries = {}
local selected = controller.applicator.active_metadata
local targets = {}
local groups = {}
for _, metadata in ipairs(app.services.registry.texturepacks.default.item_atlas) do
   if metadata.texture == "ampoule" or metadata.texture == "pocket_injector" or metadata.texture == "vial" then
      if not groups[metadata.texture] then
         targets[metadata.item] = true
         groups[metadata.texture] = metadata.item
      end
   end
end
local variants = {}
for _, entry in ipairs(game.list_prefabs()) do
   entries[entry.id] = entry
   if entry.variant_of and entry.variant_of ~= "" and selected[entry.id] then
      targets[entry.id] = true
      variants[#variants + 1] = entry.id
   end
end
local existing = 0
for _, item in ipairs(game.list_items()) do
   if selected[game.item_id(item)] and item.Sprite then
      assert(
         item.Sprite.FullPath == item.Prefab.Sprite.FullPath,
         "Existing Item.Sprite не обновлён: " .. game.item_id(item)
      )
      existing = existing + 1
   end
end
local entity = LuaUserData.CreateStatic("Barotrauma.Entity")
assert(Character.Controlled, "Нужен персонаж quickstart")
for name in pairs(targets) do
   entity.Spawner.AddItemToSpawnQueue(entries[name].reference, Character.Controlled.WorldPosition, nil, nil, nil)
end
MEDICAL_ICONS_DEV_WORLD_ITEMS = { targets = targets, variants = variants, existing = existing }
print("MEDICAL_ICONS_DEV_WORLD_PREPARED " .. tostring(existing))
