# Игровые сценарии Medical Icons

[Общие команды harness](../barotrauma_harness/README.md). Запуск из корня мода.

## Матрица клиента

**Пример:** Russian/English × 1280×720/1920×1080 с настоящим меню Medical Icons:

```powershell
python -B tools/barotrauma_harness/harness.py run --scenario tools/game_tests/medical-icons.json --owner my-chat --id mi-matrix-01 --dry-run
python -B tools/barotrauma_harness/harness.py run --scenario tools/game_tests/medical-icons.json --owner my-chat --id mi-matrix-01
```

Используйте уникальный `--id` для каждого нового прогона и устойчивый собственный `--owner` для чата. Сценарий создаёт четыре **отдельные полные копии**, ждёт их меню, запускает мир, синхронизирует варианты барьером, вызывает проверку настоящей кнопки Esc и получает четыре PNG. По умолчанию одновременно работают четыре варианта. `--parallelism N` меняет предел; большие матрицы исполняются группами, барьер относится к текущей группе. Максимум в одной матрице — 64 варианта.

Профиль одиночного стенда — [medical-icons-profile.json](medical-icons-profile.json).

## Файловый backend

Сценарий [filestore.json](filestore.json) проверяет операции файлового backend в игре.

Результаты исходной приёмки матрицы — в [evidence](evidence/README.md). Для существующих probes доступны [команды dev-клиента](../dev_client/README.md).
