# PNG backend v2.1

`MedicalIcons.V21.Images.ImageBackend` — единственный публичный static class. Подключается клиентской script-сборкой LuaCs, без IAssemblyPlugin. Публичные методы: `Fingerprint(string planJson): string`, `Compose(string planJson,string outputPath): bool`, `Exists(string path): bool`, `GetImageDimensions(string path): string`. Последний читает заголовок PNG IHDR без GPU и возвращает JSON `{width,height}` для проверки границ каталога. Ошибки вызывают исключения; Lua-мост преобразует их в goerrors. Настройки, каталог, hooks и состояние мода сюда не передаются.

План JSON: `{base_path,operations:[{atlas_path,source:{x,y,width,height},target:{x,y,width,height},clip:{x,y,width,height}}]}`. Размеры положительные целые; source и clip находятся внутри соответствующих PNG, target может начинаться вне clip. Пустые operations принимаются как [] и {}. Fingerprint — SHA-256 канонического бинарного представления плана, версии алгоритма и всех байтов используемых PNG. Порядок полей JSON значения не имеет; порядок операций имеет.

Compose читает входные файлы один раз, затем выполняет ordered source-over над исходными RGBA и nearest-neighbor `floor((target_pixel-target_origin)*source_size/target_size)` до отсечения. Отсекает по clip, сохраняя фазу масштабирования. Source PNG остаются неизменяемыми, даже если источник операции совпал с базой. Texture2D освобождаются в using. Запись идёт во временный файл рядом с выходом, flush и File.Move без перезаписи. Выход должен быть абсолютным PNG, не совпадать со входом. Lua задаёт его внутри Game.SaveFolder/ModFiles; существующие файлы кэша проверяются через Exists перед Compose. Для имени из 64 hex символов Compose проверяет совпадение fingerprint прочитанных байтов, обнаруживая изменение входа между hash и compose.

Compose требует главного клиентского потока с готовым GraphicsDevice. Fingerprint и CPU kernel проверяются без запуска игры:

```powershell
./CSharp/Client/Images/fixtures/Verify.ps1 -GameRoot <каталог-игры> -CurrentRefs <текущий-LuaCs/Content/Publicized/Windows> -ScratchPath <временный-каталог>
```

Проверка компилирует production файл Roslyn/net8 на переданных refs, исполняет настоящий CPU kernel на 8 RGBA-пикселях, проверяет порядок, альфу, отрицательное смещение увеличенной метки, nearest-neighbor и отсутствие выхода в соседнюю ячейку. Также проверяет канонизацию JSON, []/{}, изменение fingerprint при изменении байтов по тому же пути. Это не проверка GPU I/O.

Для нативной проверки загрузки и сохранения `fixtures/plan.json` содержит входы 4×2 и 3×2. Заменить base_path и все atlas_path абсолютными путями к PNG рядом с планом; вызвать Compose в игре с новым выходным путём в ModFiles. Результат 4×2 RGBA должен точно совпасть с `fixtures/pixels.json.expected`. Проверить также план с operations=[] и повтор с {}, оба должны сохранить исходную базу. Native fixture выполняется игровым стендом, никаких test-only hooks в модуль не добавлено.

## Предпросмотр

`ImageBackend.CreatePreviewRenderer()` возвращает собственный `PreviewRenderer`. Публичный `Create(string requestJson,int width,int height)` принимает тот же план плюс `base_source:{x,y,width,height}` для вырезания одной иконки. Target/clip операций находятся в локальных координатах этой иконки. Настройки и привязки по-прежнему вычисляет Lua. C# повторно использует Blend, затем ResizePreview с nearest-neighbor под экранный размер.

Возвращённый `PreviewSurface.Draw(ISpriteBatch batch,int x,int y)` рисует одну текстуру строго 1:1, без смены batch Begin/End. `PreviewSurface.Dispose()` удаляет её из списка владельца и освобождает GPU ресурс. `PreviewRenderer.Dispose()` освобождает оставшиеся поверхности и CPU-кэш исходных пикселей. LiveSurfaceCount/SourceImageCount доступны для проверки владения; Lua ограничивает LRU шестью поверхностями. Все вызовы — на главном клиентском потоке. Исходные PNG декодируются один раз за жизнь renderer; промежуточные Texture2D сразу освобождаются, кэш содержит только CPU-пиксели.

Проверено IL установленной MonoGame.Framework.Windows.NetStandard.dll: SpriteBatch.Begin при null BlendState выбирает NonPremultiplied. Upload предпросмотра сохраняет straight RGBA; premultiply здесь дал бы повторное умножение альфы и тёмные края. Контракт предназначен для текущего GUI batch этой версии игры.

Для GPU-пробы `fixtures/preview_plan.json` использует те же PNG, что composition fixture. После подстановки абсолютных путей вызвать Create(json,12,6). Ожидание GPU texture.GetData — `fixtures/preview_expected.json.pixels` (72 RGBA без интерполяции, включая полупрозрачный контрастный пиксель). Затем Draw на текущем GUI batch в целочисленной позиции: изображение должно соответствовать source-over этих RGBA на фоне. Поле texture приватное; test-only hook может прочитать его reflection. После Dispose владельца LiveSurfaceCount и SourceImageCount равны нулю.
