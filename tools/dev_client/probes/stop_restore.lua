-- Проверка исходных native Sprite после штатного stop реального app.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local applicator = app.services.controller.applicator
local game = applicator.game
-- Stop освобождает собственную таблицу; снимки и native-объекты сохраняем отдельно.
local function copy(value)
   if type(value) ~= "table" then
      return value
   end
   local result = {}
   for key, field in pairs(value) do
      result[key] = copy(field)
   end
   return result
end
local saved = {}
for name, snapshot in pairs(applicator.original_sprites) do
   saved[name] = { prefab = snapshot.prefab, value = copy(snapshot.value) }
end
local saved_holdables = {}
for item, snapshot in pairs(applicator.original_holdables) do
   if game.read_holdable(item) then
      local value = snapshot.value
      saved_holdables[#saved_holdables + 1] = {
         item = item,
         value = {
            hold_angle = value.hold_angle,
            handle1 = { x = value.handle1.x, y = value.handle1.y },
            handle2 = { x = value.handle2.x, y = value.handle2.y },
         },
      }
   end
end
assert(#saved_holdables > 0, "До stop не зафиксированы живые Holdable")
assert(
   applicator.subscribed_created == true and applicator.subscribed_removed == true,
   "Обе подписки должны быть установлены до stop"
)
local function equal(left, right, path)
   if type(left) == "table" then
      assert(type(right) == "table", path .. ": отсутствует таблица")
      for key, value in pairs(left) do
         equal(value, right[key], path .. "." .. tostring(key))
      end
   elseif type(left) == "number" then
      assert(
         type(right) == "number" and math.abs(left - right) < 0.00001,
         path .. ": число не восстановлено"
      )
   else
      assert(left == right, path .. ": значение/объект не восстановлен")
   end
end
app:stop()
assert(
   not app.started and applicator.subscribed_created == false and applicator.subscribed_removed == false,
   "Stop не снял обе подписки"
)
local count = 0
for name, snapshot in pairs(saved) do
   equal(snapshot.value, game.read_sprites(snapshot.prefab), name)
   count = count + 1
end
assert(count >= 34, "Не проверены все базовые prefabs")
local holdables = 0
for _, snapshot in ipairs(saved_holdables) do
   local current = assert(game.read_holdable(snapshot.item), "Holdable исчез во время stop")
   equal(snapshot.value, current, "holdable")
   holdables = holdables + 1
end
assert(
   holdables == #saved_holdables and holdables > 0,
   "Не проверены сохранённые до stop Holdable"
)
local result = {
   restored_prefabs = count,
   restored_holdables = holdables,
   objects_preserved = true,
   expected_holdables = #saved_holdables,
   subscribed_created = applicator.subscribed_created,
   subscribed_removed = applicator.subscribed_removed,
}
File.Write("LocalMods/medical-icons/dev-stop-restore.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_STOP_RESTORE_OK " .. json.serialize(result))
