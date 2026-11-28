-- Проверить реальное поле activeSprite через публичный Item.Sprite.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local state = assert(MEDICAL_ICONS_DEV_WORLD_ITEMS, "Сначала world_items_prepare")
local controller = app.services.controller
local game = controller.applicator.game
local targets = {}
for _, item in ipairs(game.list_items()) do
   local name = game.item_id(item)
   if state.targets[name] then
      targets[name] = item
   end
end
local count = 0
for name in pairs(state.targets) do
   assert(targets[name], "Не создан item: " .. name)
   count = count + 1
end
local paths = {}
for _, pack in ipairs({ "default", "vanilla", "default" }) do
   local desired = controller:get_accepted()
   desired.texturepack = pack
   local ok, err = controller:apply(desired)
   assert(ok, err and err:error())
   paths[pack] = {}
   for name, item in pairs(targets) do
      assert(
         item.Sprite.FullPath == item.Prefab.Sprite.FullPath,
         pack .. ": Item.Sprite удерживает старый atlas: " .. name
      )
      paths[pack][name] = item.Sprite.FullPath
   end
end
local result = {
   existing_matching = state.existing,
   spawned = count,
   variants = state.variants,
   paths = paths,
   item_sprite_switching = true,
}
File.Write("LocalMods/medical-icons/dev-world-items.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_WORLD_ITEMS_OK " .. json.serialize(result))
