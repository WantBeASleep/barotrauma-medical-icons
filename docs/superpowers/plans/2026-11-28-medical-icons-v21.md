# Medical Icons 2.1 DEV — план реализации

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans. Пользователь поручил самостоятельное выполнение с параллельными сабагентами, без промежуточных согласований.

**Goal:** Работающий DEV 2.1 с реальным конвейером, новым UI и доказательствами запуска, без выпуска.
**Architecture:** Lua владеет данными и транзакциями, адаптеры изолируют игру/диск. C# — только primitive image I/O/blend. Параллельные ветви имеют отдельные файлы, интеграция и итоговое ревью последовательны.
**Tech Stack:** Lua 5.2, LuaCs/MoonSharp, C#, ui_schema/goerrors/filestore/logger 0.1.0, Python/Pillow.
**Spec:** docs/superpowers/specs/2026-11-28-medical-icons-v21-design.md

## Общие ограничения

Прочитать AGENTS и development, соблюдать Lua style/interop, .d.lua и README на модуль, комментарии и docs по-русски. Пакеты копировать целиком, не править vendor. Исходники source и archive сохранить. Никакой релизной сборки/публикации. Рабочий каталог чата исходный, команды worktree с явным cwd. Root интегрирует и коммитит; параллельные исполнители не меняют общие конфиги и не запускают общий форматтер.

## 1. Настройки и поставки

Files: domain/settings, persistence, ui/state (только root), packages filestore/logger. Контракт settings.new({registry,store,decode_json,encode_json,read_legacy?}):defaults(), :load()->settings,warning?, :save(settings)->true|nil,err; settings.validate(registry,value)->true|nil,err; settings.copy(value). Store filestore.load/save API. Ожидаемые ошибки goerrors. Формат/пути из spec. Пакетные настройки остаются точными.

- [x] RED тесты: копии, dense/finite, неизвестная версия, повреждённый файл не перезаписан, missing/legacy/defaults, сохранение failure не считается успехом, X/Y отрицательные и >64, duplicates сохраняются.
- [x] Реализация, Busted GREEN, отдельный просмотр контракта; commit.

## 2. Композиция и общий предпросмотр

Files: composition/, csharp/images/, CSharp/Client/Images/, ui/render_data/, ui/renderer/ по необходимости, geometry/. Interface composition.new({registry,backend,cache_path}):plan(settings)->plan|nil,err; :build(settings)->artifact|nil,err. Plan {base_path,operations={{atlas_path,source={x,y,width,height},target={x,y,width,height},clip={x,y,width,height}}}}. Artifact {icon_atlas_path,texturepack,signature}. Backend fingerprint(plan)->signature|nil,err, compose(plan,output)->true|nil,err. C# bridge JSON/string либо явно описанные DTO, без состояния мода. Root регистрирует C# файлы в ModConfig.

- [x] RED: геометрия corners/negative/oversized/scale0, порядок и привязки, отсутствие паков/предметов, cache invalidation, blend RGBA и clip без spill; backend failure.
- [x] Реализация, совпадение preview/planned ops, GREEN + C# compile/pixel fixture; commit.

## 3. Применение к игре

Files: application/, game_adapter/, appearance/. Interfaces application.new({registry,game,appearance}):apply(artifact)->true|nil,err; :restore()->true|nil,err; :stop(). game предоставляет enumerate prefabs/variants/items, read/write sprite specs и holdables, подписку item.created; C# при необходимости только доступ к native операциям без решений. Снимки до первого изменения, восстановление A-only и rollback.

- [x] RED: partial failure rollback, A→B/A-only, existing+future Holdable, stop не трогает чужие hooks, inherited variants, missing prefab.
- [x] Реализация/проверка текущих native API и texture refcounts; GREEN; commit.

## 4. Изолированный игровой стенд

Files: tools/dev_client/ (Python CLI/README RU, C# startup hook и project), test-only probes. Собственный Temp runtime, refs из текущего LuaCs, никаких записей в основной профиль. Startup bypass только в копии/процессе. IPC request IDs и ответы, GPU PNG.

- [x] Сначала dry-run/изоляционные проверки, assert resolved paths; build и boot минимального профиля LuaCs+MedicalIcons; получить status Running и screenshot без OS input.
- [x] Добавить воспроизводимые probes actual UI callbacks, sprite/cache/persistence и запись evidence; commit.

## 5. Интеграция и UI

Files: ui/runtime/view/state/catalog/localization, entrypoint, ModConfig/RunConfig, texts, filelist, README/features/tooling. Startup load→build→apply. Apply целиком транзакционен; save failure откатывает предыдущий artifact; новая accepted copy только после успеха. Настройки и предупреждения локализованы; убрать stubs. Links реальны. Catalog добавляет sprites_path и валидацию rect/mappings. UI исправляет empty catalog и main-menu command, диапазоны включают legacy offsets, cache dropdown не очищается в callback.

- [x] RED controller tests startup/apply/save failure/cancel/reset; legacy UI диапазоны и empty state.
- [x] Реализация GREEN; filelist DEV2.1.0/1.15.33.2; source assets пересобрать в отдельный temp и сравнить; исправить устаревшие команды docs, не строить release.

## 6. Полная приёмка и перенос

- [ ] Busted всего Lua, C# tests, format→lint→format --check, package hashes, asset dry-run и output сравнение.
- [ ] Нативный isolated runtime: 1920×1080 и 1280×720 RU/EN, длинные строки, 6 fixture слоёв+scroll; startup/Apply/Cancel/Reset, all holdable groups/variants, reload и persistence после restart. Просмотреть GPU PNG. Исправлять причины, не скрывать ошибки.
- [ ] Независимое итоговое code review; устранить Critical/Important с regression tests; никаких test-only autorun в моде.
- [ ] Сверить source baseline, перенести готовые файлы в исходный каталог без перезаписи независимых правок. Интегрировать git, если безопасно; после merge проверить и убрать слитые worktrees/ветки по AGENTS. Финал: DEV sources, запуск/проверки/оставшиеся границы.

## Review Focus

- Сохранение старого v3 (duplicates/negative X/Y), неизвестные форматы и отказ диска не теряют данные.
- Переключение default↔vanilla обновляет живые Holdable и варианты, возвращает оригиналы на stop и не накапливает текстуры.
- Композиция и preview одинаково располагают слои, enlarged overlay не рисуется в соседней ячейке.
- Apply/save failure не даёт ложного успеха и откатывает предыдущий atlas; restart читает принятую конфигурацию.
- Изоляция стенда доказана фактическими DefaultSaveFolder/SaveFolder; пользовательские DLL/профиль/сохранения не меняются.
