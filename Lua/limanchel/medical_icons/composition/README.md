# Композиция атласа

`composition.new({registry,backend,cache_path})` создаёт сервис без обращения к игре. Каталог и settings v3 должны пройти проверку на входе приложения. `:plan(settings)` возвращает `{base_path,operations}` либо `nil,goerrors.Error` для отсутствующего пака или повреждённого внедрённого каталога. Наличие привязки к неизвестному предмету/оверлею считается ошибкой даже при scale=0. Привязки без метки для конкретного предмета не создают операцию; scale=0 пропускается. Слои сохраняют порядок и повторы.

Операция содержит `atlas_path`, исходный `source`, полный масштабированный `target` и `clip` ячейки. Геометрия совпадает с ui/render_data. Backend читает PNG, вычисляет fingerprint канонического плана, алгоритма и всех используемых PNG, выполняет nearest-neighbor и ordered source-over строго внутри clip.

`:build(settings)` возвращает `{icon_atlas_path,texturepack,signature}` либо `nil,err`. Выход — `<cache_path>/<signature>.png`. При наличии `backend.exists` готовый файл переиспользуется, иначе compose вызывается всегда. Backend обязан сохранять атомарно; ошибок хеширования/проверки/записи сервис не скрывает. Внешний controller задаёт абсолютный cache_path внутри Game.SaveFolder/ModFiles. Файлы с fingerprint неизменяемы.
