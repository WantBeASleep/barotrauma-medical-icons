-- Создать три будущих предмета через штатную очередь EntitySpawner.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local applicator = app.services.controller.applicator
local game = applicator.game
local prefabs = {}
for _, prefab in ipairs(game.list_prefabs()) do
   prefabs[prefab.id] = prefab
end
local groups = {}
for _, metadata in ipairs(app.services.registry.texturepacks.default.item_atlas) do
   if
      not groups[metadata.texture]
      and (metadata.texture == "ampoule" or metadata.texture == "pocket_injector" or metadata.texture == "vial")
   then
      groups[metadata.texture] = metadata.item
   end
end
local entity = LuaUserData.CreateStatic("Barotrauma.Entity")
local before = {}
for _, item in ipairs(game.list_items()) do
   before[item] = true
end
MEDICAL_ICONS_DEV_HOLDABLES = { groups = groups, before = before }
assert(Character.Controlled, "Нужен управляемый персонаж quickstart")
for _, name in pairs(groups) do
   entity.Spawner.AddItemToSpawnQueue(prefabs[name].reference, Character.Controlled.WorldPosition, nil, nil, nil)
end
print("MEDICAL_ICONS_DEV_SPAWN_QUEUED " .. json.serialize(groups))
