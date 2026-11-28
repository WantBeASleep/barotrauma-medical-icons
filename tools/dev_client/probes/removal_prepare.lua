-- Подготовка реального spawn/remove churn; таблица приложения не должна удерживать удалённые Item.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local controller = app.services.controller
local desired = controller:get_accepted()
desired.texturepack = "default"
local ok, err = controller:apply(desired)
assert(ok, err and err:error())
if GUI.PauseMenuOpen then
   GUI.TogglePauseMenu()
end
local game = controller.applicator.game
local before = {}
local baseline = 0
local alive
for _, item in ipairs(game.list_items()) do
   before[item] = true
   if controller.applicator.original_holdables[item] then
      alive = alive or item
   end
end
for _ in pairs(controller.applicator.original_holdables) do
   baseline = baseline + 1
end
local prefab
for _, entry in ipairs(game.list_prefabs()) do
   if entry.id == "adrenaline" then
      prefab = entry.reference
   end
end
assert(prefab and alive and Character.Controlled, "Нет native fixture")
local entity = LuaUserData.CreateStatic("Barotrauma.Entity")
MEDICAL_ICONS_DEV_REMOVAL = { before = before, baseline = baseline, alive = alive, expected = 12, observed = {} }
local observed = MEDICAL_ICONS_DEV_REMOVAL.observed
Hook.Add("item.removed", "medical-icons-dev.removal-observer", function(item)
   observed[item] = true
end)
for _ = 1, 12 do
   entity.Spawner.AddItemToSpawnQueue(prefab, Character.Controlled.WorldPosition, nil, nil, nil)
end
print("MEDICAL_ICONS_DEV_REMOVAL_QUEUED")
