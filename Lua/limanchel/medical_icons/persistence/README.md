# Хранение настроек

Выбирает нативный файловый адаптер для `medical-icons/settings.json`. При совпадении SaveFolder и DefaultSaveFolder возвращает точную поставку filestore 0.1.0; при пользовательском SaveFolder пишет тот же ключ в выбранный профиль через C# TextFiles, обходя ограничение sandbox LuaCs. Контракт load/save и стабильные ошибки совпадают с filestore; vendor не изменяется.

Legacy reader проверяет ModConfigs сначала в SaveFolder, затем в DefaultSaveFolder. Он только читает и не перезаписывает старые данные. Публичный API допускает явный файловый backend для проверки без игры.
