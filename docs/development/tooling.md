# Сборка и проверка Medical Icons

Команды выполняются из корня репозитория. Для редактирования Lua открой [рабочую область VS Code](../../.vscode/medical-icons.code-workspace) и установи рекомендованное расширение Lua Language Server. Рабочая область подключает клиентскую библиотеку LuaCs из репозитория.

## Сборка ассетов

Для сборки текстурпаков и оверлеев нужны Python и Pillow.

```powershell
python tools/build_assets/build_assets.py --dry-run
python tools/build_assets/build_assets.py
```

Первая команда проверяет входные файлы и показывает план записи. Вторая записывает результат в `assets/`. Подробности — в [описании сборщика](../../tools/build_assets/README.md).

После изменения JSON-разметки меню запусти проверку схемы.

```powershell
python tools/validate_ui_layout/validate_ui_layout.py
```

## Тесты

Тесты запускай через Busted в WSL под Lua 5.2. В дистрибутиве WSL должны быть доступны команды `busted` и `lua5.2`.

Из PowerShell в корне репозитория:

```powershell
wsl --exec busted --lua=lua5.2 --pattern='_test%.lua$' --lpath='./Lua/?.lua;./Lua/?/init.lua' Lua
```

Команда рекурсивно ищет `*_test.lua` в `Lua` согласно [правилу размещения](structure.md#тесты-lua). Параметр `--pattern` заменяет стандартный шаблон Busted `_spec`, а `--lpath` задаёт пути поиска модулей. Параметры описаны в [документации Busted](https://lunarmodules.github.io/busted/#usage).

## Форматирование и линт

Форматирование:

```powershell
python tools/luafmt/luafmt.py
```

Проверка форматирования без изменения файлов:

```powershell
python tools/luafmt/luafmt.py --check
```

Линт:

```powershell
python tools/lualint/lualint.py
```

Параметры запуска и требования — в README [luafmt](../../tools/luafmt/README.md) и [lualint](../../tools/lualint/README.md).

Selene использует `lua52` и единый `selene_std_luacs.yml` для клиента и сервера.
