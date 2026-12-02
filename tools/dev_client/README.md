# Изолированный dev-клиент

Для нескольких агентов, разных модов и матриц конфигураций используйте общий [barotrauma_harness](../barotrauma_harness/README.md). Этот специализированный dev-клиент сохраняется для существующих probes Medical Icons и прежних команд.

Стенд запускает установленную Barotrauma с LuaCs и копией текущего DEV-мода. Основная игра, профиль AppData и чужие процессы не изменяются. Ввод с рабочего стола и захват экрана ОС не используются. Это инструмент испытаний, он не включается в мод и не собирает релиз.

Нужны Windows, Python 3.10+, PowerShell 7 и установленная игра с LuaCs workshop `2559634234`. Python-зависимостей и автоматической установки нет. Сборка использует игровые Roslyn и `Basic.Reference.Assemblies.Net80.dll`; `.csproj` также допускает SDK net8 с `-p:GameRoot=<путь игры>`.

Команды выполняются из корня исходников или worktree; переданные относительные пути считаются от текущего каталога. Значения по умолчанию определяются по расположению скрипта.

```powershell
python tools/dev_client/dev_client.py --help
python tools/dev_client/dev_client.py setup --dry-run
python tools/dev_client/dev_client.py setup --capture-app
python tools/dev_client/dev_client.py build
python tools/dev_client/dev_client.py start --wait
python tools/dev_client/dev_client.py request status
python tools/dev_client/dev_client.py request console 'quickstart Azimuth'
python tools/dev_client/dev_client.py request probe isolation
python tools/dev_client/dev_client.py request screenshot
python tools/dev_client/dev_client.py stop
```

После изменения исходников:

```powershell
python tools/dev_client/dev_client.py sync --capture-app --dry-run
python tools/dev_client/dev_client.py sync --capture-app
python tools/dev_client/dev_client.py request console 'cl_reloadlua'
```

`sync` заменяет только копии `Lua`, `CSharp`, `assets`, манифестов мода и тестовых probes. `--capture-app` добавляет `MEDICAL_ICONS_DEV_APP` только в копию autorun для проверок настоящего контроллера. Исходники и startup hook не меняются. При изменении C# остановите клиент и перезапустите его после `sync`; при изменении самого hook выполните `build`. `stop` вызывает штатный `Game.Exit` и ждёт завершения; для зависшего процесса есть `stop --terminate`, проверяющий PID, абсолютный путь exe и время создания.

`setup` создаёт только `<игра>/Temp/medical-icons-dev21`, копирует DLL, Data, Submarines, x64 и workshop LuaCs; Content/DLC подключаются junction для чтения ванильных ресурсов. Не открывайте редакторы ванильного контента в этом стенде. Повторная подготовка требует `setup --overwrite`; Saves/Profile сохраняются. Все команды записи/запуска поддерживают `--dry-run`. Настройки нового профиля: Russian, 1280×720, Windowed, без паузы при потере фокуса. Для других вариантов есть `setup --overwrite --language English --width 1920 --height 1080` при остановленном клиенте.

`start` сверяет runtime DLL с подтверждённым хешем патча и проверяет разрешённый SavePath до запуска. Относительный SavePath разрешается от runtime и допускается только внутри него. Неоднозначные XML-атрибуты `savepath` с разным регистром отклоняются; `setup` нормализует их в единственный пустой `savepath`.

Изоляция `DefaultSaveFolder` выполняется до загрузки игры: только копия `Barotrauma.dll` с совпадающим SHA-256 получает замену единственного проверенного IL-вызова `SaveUtil::.cctor → Environment.GetFolderPath(LocalApplicationData)` на путь runtime/Profile. Флаг `beforefieldinit`, аргумент 28 и уникальность проверяются; изменившийся контракт прерывает setup. Исходный хеш проверяется повторно, результат записан в `save-isolation.json`. `savepath` пуст: фактические `DefaultSaveFolder` и LuaCs `Game.SaveFolder` совпадают и указывают на runtime/Profile/Daedalic Entertainment GmbH/Barotrauma. Это требуется для штатного разрешения записи LuaCsFile; произвольный SavePath этот API записи не разрешает. Native `status` проверяет оба фактических пути после инициализации.

Разрешения только копий LuaCs Windows/Client и Windows/Server записываются в runtime/Data/approvedassemblies.xml по текущему контракту `ContentPackageManager`: полный путь и MD5 точных байтов. Основной реестр не читается/не меняется. `setup` задаёт `CsRunPolicy=Enabled`, `IsCsEnabledForSession=True`, `DisableLuaSandbox=False` в defaults копии workshop и в скопированных `Data/Mods/LuaCsForBarotrauma/SettingsData.xml`: сохранённые overrides иначе имеют приоритет. Sandbox остаётся включённым. `request status` читает фактические policy/C#/sandbox из живой платформы. Никаких статических ссылок hook на LuaCs DLL нет: наблюдение использует уже загруженную сборку и существующий экземпляр платформы.

Startup hook пропускает ожидание клавиши только после `TitleScreen.LoadState>=100`, затем обслуживает IPC на игровом потоке. `DOTNET_STARTUP_HOOKS` и настройки JIT задаются только через `ProcessStartInfo.Environment` дочернего процесса; окно запускается с `WindowStyle.Hidden`. Hook устанавливается до первого `Update`. Команды не переводят окно на передний план.

Каждый запрос — JSON с уникальным `id`, атомарно переименованный в `DevIpc/<id>.request.json`. Ответ — `<id>.response.json` с `ok` и `result`; файлы сохраняются как доказательства. `console` вызывает штатный `DebugConsole.ExecuteCommand` после завершения загрузки; `lua` отправляет одну физическую строку в `cl_lua` при состоянии Running, экранируя кавычки/слеши. Ответ подтверждает диспетчеризацию, ошибки Lua проверяются в console logs и probe-артефактах. `request probe <имя>` копирует файл из `tools/dev_client/probes` в `LocalMods/medical-icons/Lua/dev_probes/<имя>.<hash>.lua` и вызывает `dofile`: hash обходит кэш старого текста LuaCs. `screenshot` читает GPU backbuffer после двух следующих Draw и сохраняет PNG рядом с ответом.

Логи и результаты находятся в runtime: `dev-hook.log`, `ConsoleLogs`, `Profile`, `DevIpc`, `save-isolation.json`, `dev-process.json`. Бинарники сборки лежат только в runtime/DevTools, в git их нет. При таймауте запрос остаётся в очереди и может выполниться позже. Перед новым запуском такие запросы получают суффикс `.abandoned`, собственные `crashreport.log`/`.last_crash.xml` архивируются в DevIpc, минимальный список LuaCs+Medical Icons восстанавливается после штатного crash recovery.

Проверки стенда:

```powershell
python -m unittest discover -s tools/dev_client -p 'test_*.py'
python tools/dev_client/dev_client.py request probe image_backend
python tools/dev_client/dev_client.py request probe ui_callbacks
python tools/dev_client/dev_client.py request probe controller
python tools/dev_client/dev_client.py request probe stop_restore
```

`image_backend` вызывает настоящий C# Compose на игровом потоке и записывает результат в `Game.SaveFolder/ModFiles/dev-fixtures/image-backend.json`. `verify_fixture.py <этот JSON>` сравнивает все RGBA-пиксели с `CSharp/Client/Images/fixtures/pixels.json` без Pillow. Повторная probe проверяет cache hit без перезаписи PNG. `ui_callbacks` строит отдельное native view с шестью слоями; `controller` вызывает настоящие callbacks app, проверяет Cancel/Reset/Apply и файл настроек. Для проверки после полного restart задайте `request lua 'MEDICAL_ICONS_DEV_CONTROLLER_MODE="restart"'`, затем снова `request probe controller`.

`stop_restore` останавливает app и сравнивает исходные объекты и параметры всех затронутых prefab/живых Holdable. Для дальнейшей работы нужен перезапуск LuaCs. `holdables_prepare` ставит по предмету трёх групп в нативную очередь спавна; после нескольких игровых кадров `holdables_check` проверяет existing items, default→vanilla и восстановление. Повторите prepare/check с `MEDICAL_ICONS_DEV_HOLDABLES_MODE="future"` при активном default для проверки `item.created`. Эти сценарии предназначены для отдельной quickstart-сессии без паузы.

Вход из настоящего Esc проверяется отдельно: после quickstart выполните `request probe pause_entry`, затем `pause_click` и `pause_reopen`. Первая probe вызывает только штатный `GUI.TogglePauseMenu`, вторая — `OnClicked.Invoke` найденной кнопки с `UserData=MedicalIconsMenuButton`, третья закрывает и повторно открывает Esc, требуя ровно одну кнопку. Прямое `app:open`, команда `medical_icons` и ручной `sync_entry` в этих проверках не используются. `pause_click` требует окно для готового ядра или новый `GUI.MessageBox` с ошибкой для недоступного. `safe_platform` проверяет Identifier и наличие уже зарегистрированных C# API при включённом sandbox; отсутствие необязательного типа записывает как диагностический результат.

`custom_save` требует холодного запуска с `savepath="CustomSave"` и проверяет общий C# backend filestore в runtime/CustomSave: UTF-8, замену и сохранность legacy. `save_failure` временно заменяет метод `settings.save`, нажимает настоящий Apply, восстанавливает метод и проверяет rollback native sprite paths, accepted/artifact и файла. Для инспекции промежуточных JSON смотрите `LocalMods/medical-icons/dev-*.json`; после sync они сохраняются, после setup исходные probes копируются повторно.

`request preview-fixture` сравнивает 72 RGBA нативной preview texture и настоящий GPU Draw с эталоном 12×6. `gui_geometry` записывает Rect/MinSize/MaxSize/RelativeSize/NonScaledSize; `preview_lifetime` проверяет 6→0 surfaces при закрытии. `dropdown_duplicates` проверяет stale choice и отложенное обновление списка после `ui_callbacks`.

Регрессии review: `relative_save` требует холодного запуска с `savepath="RelativeSave"` в runtime-конфиге; `unknown_fields` и `bad_catalog` временно меняют только runtime-данные и восстанавливают их. `bad_catalog` дополнительно требует кнопку оболочки, сообщение GUI и успешное восстановление ядра без старой ошибки. Для удаления предметов последовательно выполните `removal_prepare`, несколько кадров, `removal_queue`, несколько кадров, `removal_stop`, несколько кадров, `removal_check`: проверяются освобождение strong refs и настоящая отписка hook. Все эти сценарии оставляют production-исходники нетронутыми. Текущие проверки CLI: 12 Python tests.

Нативные результаты и границы проверки — в [native-smoke.md](native-smoke.md).

Отдельная приёмка настоящего входа Esc со стандартным sandbox, включая отключённый C#, — в [evidence/esc-smoke.md](evidence/esc-smoke.md).

`ui_polish` после открытия настоящего окна записывает геометрию образцов/подсказки и цвета. `MEDICAL_ICONS_DEV_POLISH.selected()` выбирает строку штатным ListBox.Select(0), `hover()` временно выставляет Hover только перед Draw нужной строки, `record("selected"/"hover")` сохраняет результат после кадра, `clear()` снимает хук и выбор. Перед PNG закройте нативную консоль через `LuaUserData.CreateStatic("Barotrauma.DebugConsole").IsOpen=false`. Это visual-фикстура без движения мыши; её результат — [evidence/ui-polish.md](evidence/ui-polish.md).
