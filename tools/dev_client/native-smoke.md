# Нативный smoke 28.11.2026

Windows Barotrauma 1.15.33.2, workshop LuaCs 1.0.121 (`9a0a459131`), Russian, GPU backbuffer 1280×720. Запуск через собственный startup hook без OS input. Все пути ниже относительно `<игра>/Temp/medical-icons-dev21`.

Проверено исполнением:

| Проверка | Результат и артефакт |
| --- | --- |
| Boot | MainMenuScreen / LoadedNoExec → `quickstart Azimuth` → GameScreen / Running; request `87773754e1b24193900e301f71a9315b` |
| Изоляция | Фактические SaveUtil.DefaultSaveFolder и Game.SaveFolder равны `Profile/Daedalic Entertainment GmbH/Barotrauma`; `ModFiles/dev-isolation.txt` |
| C# и GPU | LuaCs скомпилировал исходный ImageBackend; Compose создал PNG 4×2, `verify_fixture.py` подтвердил 8/8 RGBA, nearest, alpha, clip; `ModFiles/dev-fixtures/image-backend.json` |
| Native GUI | 6 повторных слоёв, прокрутка=1; настоящий OnClicked.Invoke для Apply/Cancel/Reset/sample и OnMoved.Invoke/SelectItem; `LocalMods/medical-icons/dev-ui-callbacks.json` |
| Реальный app | startup без warning; Cancel отбрасывает черновик; Reset меняет только черновик; Apply сохраняет vanilla и scale=1.5; повторный Apply сохраняет signature; `LocalMods/medical-icons/dev-controller.json` |
| Полный restart | Новая VM загрузила сохранённый vanilla/scale=1.5 и применила кэш; console marker `MEDICAL_ICONS_DEV_RESTART_OK vanilla` |
| Stop/restore | 36 prefab, включая 2 варианта, и 16 живых Holdable восстановлены; Sprite object и снимки параметров совпали; подписка снята; `LocalMods/medical-icons/dev-stop-restore.json` |
| Existing Holdable | Нативно созданы adrenaline/ampoule, combatstimulantsyringe/pocket_injector, antinarc/vial; default выставляет угол 7 и handles (-3,-7)/(-2,-8)/(-2,-9), vanilla восстанавливает исходные; `dev-holdables-existing.json` |
| Future Holdable | Те же три группы созданы при активном default и получили параметры через настоящий item.created; `dev-holdables-future.json` |
| Произвольный SavePath | `persistence.new` с runtime/CustomSave и настоящим C# TextFiles сохранил/заменил/прочитал UTF-8, legacy не изменён, `.tmp` отсутствуют; `dev-custom-save.json` |
| Отказ записи | При временной инжекции ошибки только в `settings.save` настоящий Apply выполнил compose/game apply и откат; accepted/artifact/файл сохранены, пути inventory/world у 36 prefab прежние, показано сообщение ошибки; `dev-save-failure.json` |

GPU PNG просмотрены: `DevIpc/bb205eac04364e04a8522543f6875d96.png` (исходное меню), `92a7952f431f4f75a2909fa76c35c5ed.png` (6 слоёв), `504417d2a32f4ac9b11e67f4f88f4a10.png` (реальный startup), `7c58913b2baa4f41ac9d18961d138c24.png` (Apply). Это промежуточная версия UI: исправления размеров кнопок и composited preview требуют повторного визуального прогона после итогового sync.

Проверка stop сравнивает adapter snapshot с RelativeOrigin и size; отдельный случай XML size≠sourceRect/raw Sprite.Origin здесь не утверждается. Этот smoke не заменяет итоговую матрицу 1920×1080/1280×720 RU/EN и проверку сбоев файловой системы.

Изменён только проверенный IL в копии Barotrauma.dll; реестр доверия и CsRunPolicy находятся в копии. Исходная DLL совпадала с копией до патча и сохранила SHA-256 после патча. Контракт и хеши записаны в `save-isolation.json`.
