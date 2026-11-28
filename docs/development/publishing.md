# Сборка для Steam Workshop

Запускай упаковщик из рабочей копии с именем `DEV-…` в `LocalMods`. Он вычисляет имя соседней папки из имени проекта, убирая префикс `DEV`. В каталоге `barotrauma-medical-icons` проверка имени останавливает упаковку, в том числе при `--dry-run`.

Из корня такой рабочей копии проверь план копирования.

```powershell
python tools/workshop_build/build_workshop.py --dry-run
```

Команда без `--dry-run` заменяет содержимое целевой папки. В сборку входят `filelist.xml`, `ModConfig.xml`, `CSharp/`, `Lua/`, `assets/` и `preview/logo.gif`. Упаковщик устанавливает Workshop ID и переключает скопированную Lua-точку входа в режим `prod`. [Параметры упаковщика](../../tools/workshop_build/README.md)
