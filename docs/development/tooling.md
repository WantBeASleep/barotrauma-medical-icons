# Сборка и проверка Medical Icons

## Параллельные игровые стенды

Общий [harness](../../tools/barotrauma_harness/README.md) запускает независимые клиенты/серверы с разными модами и конфигами. [Локальный skill](../../.codex/skills/barotrauma-testing/SKILL.md) описывает порядок испытаний агента. Матрица Russian/English × 1280×720/1920×1080:

```powershell
python -B tools/barotrauma_harness/harness.py run --scenario tools/barotrauma_harness/examples/medical-icons.json --owner my-chat --id mi-check-01 --dry-run
```

Для настоящего прогона уберите `--dry-run` и задайте свои owner/ID. Инструмент переносится в другой мод вместе с локальным skill копированием двух папок; глобальная установка не требуется.

Команды выполняются из корня репозитория. Для редактирования Lua открой [рабочую область VS Code](../../.vscode/medical-icons.code-workspace) и установи рекомендованное расширение Lua Language Server. Рабочая область подключает клиентскую библиотеку LuaCs из репозитория.

## Сборка ассетов

Для сборки текстурпаков и оверлеев нужны Python 3.11+ и Pillow 13.0.0 в общем `_vendor` корня проекта. Установка: `python -m pip install --target _vendor Pillow==13.0.0`.

```powershell
python tools/build_assets/build_assets.py --dry-run
python tools/build_assets/build_assets.py --assets-dir .superpowers/rebuilt-assets --clean
```

Первая команда проверяет входные файлы и показывает план записи. Вторая записывает проверочную сборку в отдельный каталог. Для намеренного обновления `assets/` уберите `--assets-dir`; исходники в `source/` сохраняются. Подробности — в [описании сборщика](../../tools/build_assets/README.md).

После изменения JSON-разметки меню проверьте её публичным `ui_schema:parse`, которому не нужен игровой GUI. Из PowerShell:

```powershell
@'
local schema = require("limanchel.pkg.ui_schema.v0_1_0.ui_schema").new()
local file = assert(io.open("Lua/limanchel/medical_icons/ui/view/main.json", "r"))
local text = file:read("*a")
file:close()
local document, err = schema:parse(text)
assert(document, err and err:error())
print("Разметка проверена")
'@ | wsl --exec env 'LUA_PATH=./Lua/?.lua;./Lua/?/init.lua;;' lua5.2 -
```

Проверка разбора не заменяет проверку размеров и обработчиков меню в игровом клиенте.

## Тесты

Тесты запускай через Busted в WSL под Lua 5.2. В дистрибутиве WSL должны быть доступны команды `busted` и `lua5.2`.

Из PowerShell в корне репозитория:

```powershell
wsl --exec env 'LUA_PATH=./Lua/?.lua;./Lua/?/init.lua;;' lua5.2 /usr/bin/busted --pattern='_test%.lua$' Lua
```

Команда рекурсивно ищет `*_test.lua` в `Lua` согласно [правилу размещения](structure.md#тесты-lua). Параметр `--pattern` заменяет стандартный шаблон Busted `_spec`, а `LUA_PATH` задаёт пути поиска модулей. Явный запуск `lua5.2 /usr/bin/busted` сохраняет аргументы с точками с запятой при передаче из PowerShell в WSL. Параметры описаны в [документации Busted](https://lunarmodules.github.io/busted/#usage).

Проверки сборщика на временных PNG и каталогах:

```powershell
python -B -m unittest discover -s tools/build_assets -p test_build_assets.py -v
```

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
