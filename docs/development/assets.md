# Сборка ассетов и проверка меню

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

Проверки сборщика на временных PNG и каталогах:

```powershell
python -B -m unittest discover -s tools/build_assets -p test_build_assets.py -v
```
