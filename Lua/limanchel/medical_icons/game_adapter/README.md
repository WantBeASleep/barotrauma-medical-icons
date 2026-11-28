# Адаптер Barotrauma

Предоставляет контракт `application` над текущими prefab и живыми Item. Конструктор делает доступными конкретные закрытые Sprite.Init/DisposeTexture/offset и setter InventoryIcon; эта совместимость проверяется игровым стендом.

Снимок Sprite содержит исходный объект, путь, прямоугольник, относительный origin, offset, rotation и depth. Перед Init адаптер освобождает прежнюю текстурную ссылку, сохраняя объект чужого Sprite. При восстановлении запись выполняется в сохранённый snapshot.object; если другой мод заменил inventory/world ссылку prefab, его Sprite и ссылка не меняются. Собственный созданный inventory Sprite удаляется при восстановлении исходного nil ровно один раз; InventoryIcon обнуляется только если всё ещё указывает на него. Повторное применение одинаковой спецификации не перегружает текстуру. Удалённые игровые предметы пропускаются.

Подписки `subscribe_created`/`unsubscribe_created` используют `item.created`, `subscribe_removed`/`unsubscribe_removed` — `item.removed`. Callback удаления получает один Item после `Item.Remove`; обработчик должен допускать повторное событие. Имена и аргумент подтверждены по LuaScriptManagementService/RegisterLuaEvents, IEventItemRemoved и HarmonyEventPatchesService установленной LuaCs DLL 1.0.121 (commit a6455eff). Снимается только переданный id.
