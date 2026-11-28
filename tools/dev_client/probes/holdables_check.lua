-- Сравнить реальные Holdable после обработки очереди спавна.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local state = assert(MEDICAL_ICONS_DEV_HOLDABLES, "Сначала holdables_prepare")
local controller = app.services.controller
local applicator = controller.applicator
local game = applicator.game
local expected = { ampoule = { -3, -7 }, pocket_injector = { -2, -8 }, vial = { -2, -9 } }
local mode = MEDICAL_ICONS_DEV_HOLDABLES_MODE or "existing"
local found = {}
for _, item in ipairs(game.list_items()) do
   if not state.before[item] then
      local name = game.item_id(item)
      for group, identifier in pairs(state.groups) do
         if identifier == name then
            local holdable = game.read_holdable(item)
            assert(holdable, "У предмета нет Holdable: " .. name)
            found[group] = { item = item, original = holdable }
         end
      end
   end
end
for group in pairs(expected) do
   assert(found[group], "Не создана группа: " .. group)
end
if mode == "existing" then
   local desired = controller:get_accepted()
   desired.texturepack = "default"
   local ok, err = controller:apply(desired)
   assert(ok, err and err:error())
end
local result = { mode = mode, groups = {} }
for group, entry in pairs(found) do
   local value = game.read_holdable(entry.item)
   local point = expected[group]
   assert(math.abs(value.hold_angle - 7) < 0.00001, "HoldAngle: " .. group)
   assert(value.handle1.x == point[1] and value.handle1.y == point[2], "Handle1: " .. group)
   assert(value.handle2.x == point[1] and value.handle2.y == point[2], "Handle2: " .. group)
   result.groups[group] = { hold_angle = value.hold_angle, handle1 = value.handle1, handle2 = value.handle2 }
end
if mode == "existing" then
   local desired = controller:get_accepted()
   desired.texturepack = "vanilla"
   local ok, err = controller:apply(desired)
   assert(ok, err and err:error())
   for group, entry in pairs(found) do
      local value = game.read_holdable(entry.item)
      assert(value.hold_angle == entry.original.hold_angle, "Угол не восстановлен: " .. group)
      assert(
         value.handle1.x == entry.original.handle1.x and value.handle1.y == entry.original.handle1.y,
         "Handle не восстановлен: " .. group
      )
   end
   result.restored = true
   desired.texturepack = "default"
   assert(controller:apply(desired))
end
File.Write("LocalMods/medical-icons/dev-holdables-" .. mode .. ".json", json.serialize(result))
print("MEDICAL_ICONS_DEV_HOLDABLES_OK " .. json.serialize(result))
