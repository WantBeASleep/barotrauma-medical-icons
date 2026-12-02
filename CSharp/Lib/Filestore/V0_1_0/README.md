# Файловые примитивы filestore 0.1.0

Обязательная C#-часть Lua-пакета `limanchel.pkg.filestore.v0_1_0.filestore`. Поставляется вместе с его Lua-каталогом; не зависит от Medical Icons. `FilestorePlugin` экспортирует FileBackend до Autorun и снимает регистрацию при Dispose.

`GetFullPath(path)` канонизирует путь от рабочего каталога игры. `Exists`, `Read`, `CreateDirectory`, `Write`, `Move`, `Delete` выполняют операции System.IO. Read отсутствующего файла выбрасывает исключение; отсутствие проверяется через Exists. Write пишет UTF-8 без BOM и сбрасывает поток, Move заменяет назначение. Временное имя `.filestore-tmp`, проверка ключа, обработка ошибок и очистка принадлежат Lua-пакету.

Все аргументы и результаты — строки, bool или void. Состояние мода, выбор профиля и сериализация в C# отсутствуют. Подробнее — [контракт пакета](../../../../Lua/limanchel/pkg/filestore/v0_1_0/README.md).
