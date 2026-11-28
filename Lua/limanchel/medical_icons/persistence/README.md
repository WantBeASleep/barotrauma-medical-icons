# Хранение настроек

Выбирает нативный файловый адаптер для `medical-icons/settings.json`. Добавляет `ModFiles/` к ключу на стороне мода. При совпадении SaveFolder и DefaultSaveFolder передаёт полный относительный ключ пакету filestore 0.1.0; при пользовательском SaveFolder пишет тот же ключ в выбранный профиль через C# TextFiles, обходя ограничение sandbox LuaCs. Контракт load/save и стабильные ошибки совпадают с filestore; путь к настройкам остаётся прежним.

Legacy reader проверяет ModConfigs сначала в SaveFolder, затем в DefaultSaveFolder. Он только читает и не перезаписывает старые данные. Публичный API допускает явный файловый backend для проверки без игры.
