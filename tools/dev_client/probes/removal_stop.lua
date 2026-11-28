-- Проверить немедленное освобождение ссылок, затем проверить отписку настоящим событием.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local state = assert(MEDICAL_ICONS_DEV_REMOVAL, "Сначала removal_queue")
local application = app.services.controller.applicator
for _, item in ipairs(state.items) do
   assert(item.Removed and state.observed[item], "Native remove не выполнен")
   assert(
      application.original_holdables[item] == nil,
      "Удалённый Item удерживается приложением"
   )
end
local after = 0
for _ in pairs(application.original_holdables) do
   after = after + 1
end
assert(after <= state.baseline, "Таблица holdables растёт после удаления")
state.after = after
app:stop()
state.application = application
state.marker = { dev_sentinel = true }
application.original_holdables[state.alive] = state.marker
LuaUserData.CreateStatic("Barotrauma.Entity").Spawner.AddEntityToRemoveQueue(state.alive, nil)
print("MEDICAL_ICONS_DEV_REMOVAL_STOPPED")
