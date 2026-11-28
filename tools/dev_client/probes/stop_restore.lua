-- Проверка исходных native Sprite после штатного stop реального app.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local applicator = app.services.controller.applicator
local game = applicator.game
local saved = applicator.original_sprites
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
assert(not app.started and not applicator.subscribed, "Stop не снял подписку")
local count = 0
for name, snapshot in pairs(saved) do
   equal(snapshot.value, game.read_sprites(snapshot.prefab), name)
   count = count + 1
end
assert(count >= 34, "Не проверены все базовые prefabs")
local holdables = 0
for item, snapshot in pairs(applicator.original_holdables) do
   local current = game.read_holdable(item)
   if current then
      equal(snapshot.value, current, "holdable")
      holdables = holdables + 1
   end
end
local result = {
   restored_prefabs = count,
   restored_holdables = holdables,
   objects_preserved = true,
   subscribed = applicator.subscribed,
}
File.Write("LocalMods/medical-icons/dev-stop-restore.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_STOP_RESTORE_OK " .. json.serialize(result))
