# Medical Icons 2.1 DEV

Клиентский мод Barotrauma: выбор базового текстурпака, редактируемые слои оверлеев, предпросмотр и применение к инвентарным иконкам, мировым спрайтам и удерживаемым предметам. Это DEV-вариант с исходниками в `source/` и `CSharp/`, без релизной упаковки.

Включите этот локальный пакет вместо Workshop Medical Icons и клиентский LuaCs с разрешёнными C#-скриптами. Целевая платформа — Windows Barotrauma 1.15.33.2 / LuaCs 1.0.121. Lua sandbox можно оставить включённым. Начните игру или редактор и откройте **Medical Icons** из меню паузы либо командой `medical_icons`. [Управление меню](docs/features/menu/README.md).

Настройки v3 сохраняются в `<Game.SaveFolder>/ModFiles/medical-icons/settings.json`; прежний файл `ModConfigs/medical-icons/settings.json` только читается для миграции. [Поведение конвейера и восстановление](docs/features/runtime/README.md).

UI использует точные поставки `ui_schema`, `goerrors`, `filestore` и `logger` 0.1.0. Логика и управление находятся в Lua; C# выполняет операции с изображениями и файловый I/O при ограничениях LuaCs.

- [Меню, текстуры, оверлеи и атласы](docs/features/README.md)
- [Соглашения разработки и скиллы](docs/development/README.md)
- [Команды сборки и проверок](docs/development/tooling.md)
- [Изолированный игровой стенд](tools/dev_client/README.md) без ввода ОС, со своим профилем и GPU-скриншотами
- [Проверка кнопки Esc и Lua sandbox](tools/dev_client/evidence/esc-smoke.md), [кнопка в игре](preview/dev-esc-menu.png)
- [Нативная приёмка DEV 2.1](tools/dev_client/evidence/native-smoke.md), [интерфейс 1280×720 RU](preview/dev-ui-1280-ru.png) и [1920×1080 EN](preview/dev-ui-1920-en.png)
- [Рабочая область VS Code](.vscode/medical-icons.code-workspace) с клиентскими аннотациями LuaCs для расширения Lua Language Server
- [Описание для Workshop на русском](workshop_description_ru.bbcode) и [на английском](workshop_description_en.bbcode)
