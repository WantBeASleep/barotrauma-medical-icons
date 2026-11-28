# Файловые примитивы

`MedicalIcons.V21.Files.TextFiles.Read(path)` возвращает текст UTF-8 либо null при отсутствии файла. `WriteAtomic(path,text)` создаёт соседний временный файл UTF-8 без BOM, сбрасывает его на диск и заменяет целевой через `File.Move(..., true)`. Ошибки выбрасываются в Lua; временный файл удаляется.

Lua явно регистрирует static type. C# не хранит настройки и не выбирает профиль. Адаптер использует запись только при custom SaveFolder: sandbox LuaCs 1.0.121 разрешает запись filestore в DefaultSaveFolder. Для стандартного профиля используется неизменённый filestore 0.1.0.
