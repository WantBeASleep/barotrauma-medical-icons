-- Вызывается после обработки очереди спавна.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
local state = assert(MEDICAL_ICONS_DEV_REMOVAL, "Сначала removal_prepare")
local application = app.services.controller.applicator
local game = application.game
local entity = LuaUserData.CreateStatic("Barotrauma.Entity")
state.items = {}
for _, item in ipairs(game.list_items()) do
   if not state.before[item] and game.item_id(item) == "adrenaline" then
      assert(application.original_holdables[item], "Future item не отслежен")
      state.items[#state.items + 1] = item
      entity.Spawner.AddEntityToRemoveQueue(item, nil)
   end
end
assert(#state.items >= state.expected, "Не созданы все fixture items")
print("MEDICAL_ICONS_DEV_REMOVAL_ENQUEUED " .. tostring(#state.items))
