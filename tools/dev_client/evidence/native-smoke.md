# Итоговый нативный прогон DEV 2.1

28.11.2026. Barotrauma 1.15.33.2, workshop LuaCs 1.0.121. AssemblyInformationalVersion игры: `1.15.33.2+9a0a459131613b4285fe9f2ea829a4311826bd7e`; загруженного LuaCs.Temp/Client: `1.0.0-dev+a6455eff7264073122a17867753b41e8187315c6`.

Все runtime-пути ниже относительны к `Temp/medical-icons-dev21`. Аккаунтные данные исключены. Production Lua/CSharp/assets побайтно совпадали с runtime-копией; исключение — разрешённый test-only autorun capture и probes.

## GPU и GUI

Настоящий ImageBackend.Compose подтвердил 8/8 RGBA эталона 4×2. Повторный вызов использует immutable cache. Итоговый PreviewRenderer/Create/Draw: 72/72 raw RGBA и 72/72 GPU пикселей 12×6 на чёрном RenderTarget, tolerance1, scale1. Ответ: `DevIpc/90911b9c7e244cc28a9c1a8db82d8bcf.response.json`, изображение с тем же именем `.preview.png`.

Матрица после production style fix `beaa83a`, все PNG просмотрены: 6 legacy-слоёв, scroll=1, длинные подписи, полные рамки footer/sample, резкий NN preview, без перекрытия hint.

| Язык | Backbuffer | GPU PNG | Footer/sample/dropdown px |
| --- | --- | --- | --- |
| Russian | 1280×720 | `DevIpc/3e2cb7b1480e4ca995672790d327cdb5.png` | 30/46/26 |
| English | 1280×720 | `DevIpc/17e971732558413b8225892b8b674238.png` | 30/46/26 |
| Russian | 1920×1080 | `DevIpc/71d6308a8bce40a0a6bc82d9d74749c5.png` | 38/64/32 |
| English | 1920×1080 | `DevIpc/686eeda2846148598418560b65157f02.png` | 38/64/32 |

Базовые кадры настоящего app без stress перенесены в `preview/dev-ui-1280-ru.png` и `preview/dev-ui-1920-en.png`. Runtime-оригиналы: `596be7a0634f45b18527e00007b1402f.png` и `d8adc607cef44302b66a4ba85c248f92.png`.

Native OnClicked.Invoke/OnMoved.Invoke/SelectItem отработали. Legacy dropdown `[a,a,…]→free→occupied` отклоняет stale choice, Timer обновляет собственный список, освобождённый набор выбирается снова. LiveSurfaceCount=6 после Draw и 0 после Window.close.

## Функциональность и итоговые регрессии

| Проверка | Результат | Runtime JSON в LocalMods/medical-icons |
| --- | --- | --- |
| Controller | Startup без warning, Cancel отбрасывает черновик, Reset не меняет accepted, Apply сохраняет настройки, повторный Apply сохраняет signature | `dev-controller.json` |
| Persistence restart | Новая VM восстановила vanilla/scale1.5 и применила кэш | console marker `MEDICAL_ICONS_DEV_RESTART_OK vanilla` |
| Save failure | Реальные compose/apply/rollback, accepted/artifact/файл прежние, inventory/world пути 36 prefab восстановлены | `dev-save-failure.json` |
| Stop/restore | Независимые снимки ДО stop: 36 prefab и 30/30 живых Holdable совпали; subscribed_created=false, subscribed_removed=false | `dev-stop-restore.json` |
| Holdable | Existing/future ampoule, pocket_injector, vial: угол7, handles(-3,-7)/(-2,-8)/(-2,-9); vanilla восстанавливает оригиналы | `dev-holdables-existing.json`, `dev-holdables-future.json` |
| Item.Sprite | 29 existing и 5 spawned items, включая 2 huskeggs-варианта: настоящий activeSprite меняет world atlas default→vanilla→default | `dev-world-items.json` |
| CustomSave | Настоящий C# adapter: UTF-8, замена, legacy не изменён, временных файлов0 | `dev-custom-save.json` |
| RelativeSave | Холодный startup и Apply; settings и PNG имеют абсолютные пути внутри runtime/RelativeSave | `dev-relative-save.json` |
| Unknown fields | Неизвестное поле v3 даёт warning, источник не переписывается, исходный файл восстановлен | `dev-unknown-fields.json` |
| Bad catalog | Missing overlay отклоняет настоящий startup до apply, пути prefab не меняются, metadata восстановлена | `dev-bad-catalog.json` |
| Remove lifecycle | 12 native spawn/remove, strong-ref таблица17→17, удалённые ключи nil; отдельное событие после stop доказывает отписку remove hook | `dev-removal.json` |

Изоляция проверена фактическими DefaultSaveFolder/Game.SaveFolder и hash копии DLL. Основная DLL сохранила SHA-256 `1F84417676AFCD4092902AA8E120A6C6306B2BD52812B1F1A85739F262549ACB`. Start fail-closed проверяет подтверждённый patched DLL, профиль и SavePath; неоднозначный регистр XML SavePath отклоняется, setup нормализует его.

Итоговые проверки стенда: 11 Python tests, scoped StyLua/Selene0, PNG RGBA verifier. Основной std и пользовательский профиль не менялись. В свежем MainMenu/LoadedNoExec LuaCs не исполняет autorun; команда регистрируется после начала игры или редактора.

Собственный процесс штатно остановлен и отсутствие PID подтверждено. Runtime сохранён, окончательный config `savepath=""`, default save/profile полностью внутри runtime. Новых пользовательских/чужих процессов стенд не останавливал.
