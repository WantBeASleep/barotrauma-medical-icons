# Мост PNG

`images.new({encode_json,api?})` предоставляет backend для composition. Без тестового api регистрирует только `MedicalIcons.V21.Images.ImageBackend` через LuaUserData.RegisterType и получает static userdata через CreateStatic. Нужен включённый C# и клиентская script-сборка `CSharp/Client/Images/ImageBackend.cs` в ModConfig.

C# получает только JSON string и output string; Lua-таблицы не преобразуются в DTO. Публичные сигнатуры: `string Fingerprint(string planJson)`, `bool Compose(string planJson,string outputPath)`, `bool Exists(string path)`. Мост возвращает обычный результат или `nil,goerrors.Error`, оборачивая CLR/JSON исключения. encode_json передаётся явно, например json.serialize; пустые operations допустимы как [] и {}.

Compose вызывается в главном клиентском потоке после появления GraphicsDevice. Все Texture2D принадлежат вызову и освобождаются в using; ссылки на Lua, hooks и состояние мода в C# не сохраняются. Каталог кэша задаёт Lua-controller внутри Game.SaveFolder/ModFiles.
