# Нативный smoke 28.11.2026

Windows Barotrauma 1.15.33.2 (game commit `9a0a459131`), workshop LuaCs 1.0.121 (assembly commit `a6455eff7264073122a17867753b41e8187315c6`), Russian, GPU backbuffer 1280×720. Запуск через собственный startup hook без OS input. Все пути ниже относительно `<игра>/Temp/medical-icons-dev21`.

Проверено исполнением:

| Проверка | Результат и артефакт |
| --- | --- |
| Boot | MainMenuScreen / LoadedNoExec → `quickstart Azimuth` → GameScreen / Running; request `87773754e1b24193900e301f71a9315b` |
| Изоляция | Фактические SaveUtil.DefaultSaveFolder и Game.SaveFolder равны `Profile/Daedalic Entertainment GmbH/Barotrauma`; `ModFiles/dev-isolation.txt` |
| C# и GPU | LuaCs скомпилировал исходный ImageBackend; Compose создал PNG 4×2, `verify_fixture.py` подтвердил 8/8 RGBA, nearest, alpha, clip; `ModFiles/dev-fixtures/image-backend.json` |
| Native GUI | 6 повторных слоёв, прокрутка=1; настоящий OnClicked.Invoke для Apply/Cancel/Reset/sample и OnMoved.Invoke/SelectItem; `LocalMods/medical-icons/dev-ui-callbacks.json` |
| Реальный app | startup без warning; Cancel отбрасывает черновик; Reset меняет только черновик; Apply сохраняет vanilla и scale=1.5; повторный Apply сохраняет signature; `LocalMods/medical-icons/dev-controller.json` |
| Полный restart | Новая VM загрузила сохранённый vanilla/scale=1.5 и применила кэш; console marker `MEDICAL_ICONS_DEV_RESTART_OK vanilla` |
| Stop/restore | Итоговый прогон: 36 prefab, включая 2 варианта, и 30/30 живых Holdable восстановлены по отдельным снимкам до stop; оба флага subscribed_created/removed=false; `LocalMods/medical-icons/dev-stop-restore.json` |
| Existing Holdable | Нативно созданы adrenaline/ampoule, combatstimulantsyringe/pocket_injector, antinarc/vial; default выставляет угол 7 и handles (-3,-7)/(-2,-8)/(-2,-9), vanilla восстанавливает исходные; `dev-holdables-existing.json` |
| Future Holdable | Те же три группы созданы при активном default и получили параметры через настоящий item.created; `dev-holdables-future.json` |
| Произвольный SavePath | `persistence.new` с runtime/CustomSave и настоящим C# TextFiles сохранил/заменил/прочитал UTF-8, legacy не изменён, `.tmp` отсутствуют; `dev-custom-save.json` |
| Отказ записи | При временной инжекции ошибки только в `settings.save` настоящий Apply выполнил compose/game apply и откат; accepted/artifact/файл сохранены, пути inventory/world у 36 prefab прежние, показано сообщение ошибки; `dev-save-failure.json` |
| NN preview GPU | 72/72 raw RGBA и 72/72 пикселей настоящего Draw на чёрный RenderTarget; tolerance1, scale1; `DevIpc/90911b9c7e244cc28a9c1a8db82d8bcf.response.json` |
| RelativeSave | Холодный startup и Apply создали абсолютные settings/PNG внутри runtime/RelativeSave; `dev-relative-save.json` |
| Удаление Item | 12 нативно созданных/удалённых предметов, original_holdables 17→17, удалённые ключи освобождены; отдельный event после stop подтвердил отписку remove hook; `dev-removal.json` |
| Неподдерживаемые данные | Неизвестное поле v3 даёт warning и не переписывается; missing overlay в metadata отклоняется до apply; исходные файлы восстановлены; `dev-unknown-fields.json`, `dev-bad-catalog.json` |

Итоговая матрица RU/EN 1280×720/1920×1080 выполнена и просмотрена после исправления стилей. Шесть legacy-слоёв, scroll=1, длинные подписи, правильные рамки footer/sample, резкий NN preview. Базовые кадры без stress: [1280 RU](../../preview/dev-ui-1280-ru.png), [1920 EN](../../preview/dev-ui-1920-en.png). Точные runtime PNG и геометрия — в [подробном отчёте](evidence/native-smoke.md).

Проверка stop сохраняет независимые снимки живых Holdable до очистки внутренних таблиц и требует ненулевое совпадающее количество после stop. Проверены объекты Sprite, пути, rect, RelativeOrigin, offset, rotation, depth и size. На свежем главном меню LuaCs LoadedNoExec не исполняет autorun: команда Medical Icons доступна после начала игры/редактора.

Изменён только проверенный IL в копии Barotrauma.dll; реестр доверия и CsRunPolicy находятся в копии. Исходная DLL совпадала с копией до патча и сохранила SHA-256 после патча. Контракт и хеши записаны в `save-isolation.json`.
