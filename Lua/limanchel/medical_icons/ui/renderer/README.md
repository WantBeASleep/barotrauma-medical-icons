# Предпросмотр иконок

`renderer.new(registry,api?)` создаёт painter; `:draw(batch,component,draw_data,display_scale)` сохраняет контракт меню. Lua строит план одной иконки из render_data: base_source выбирает ячейку базового PNG, операции находятся в локальных координатах и ограничены этой ячейкой. C# применяет тот же pixel kernel, что и composition, увеличивает или уменьшает итог nearest-neighbor до целочисленного экранного размера и рисует одну Texture2D в масштабе 1:1. Begin/End общего GUI batch не вызываются.

Это исключает смешение соседних texel при GUI LinearSampler и количество Lua→C# вызовов, зависящее от числа пикселей/слоёв. В установленном форке MonoGame Begin с пустым BlendState использует NonPremultiplied; предпросмотр загружает straight RGBA, как PNG composition. Размер и позиция выравниваются по экранным пикселям.

Lua LRU хранит не более шести поверхностей по ссылке на неизменяемый draw_data и экранным размерам. GUI-компоненты не сохраняются. Старый ресурс освобождается до создания нового; повторный draw не сериализует JSON и не читает PNG. `:clear_cache()` освобождает GPU-поверхности при закрытии окна; `:dispose()` также очищает CPU-кэш исходных PNG и допускает повторный вызов. После изменения ассетов нужно создать новый painter.

Native API в одном ImageBackend.cs: ImageBackend.CreatePreviewRenderer() → PreviewRenderer; PreviewRenderer.Create(request_json,width,height) → PreviewSurface; PreviewSurface.Draw(batch,x,y), Dispose(). Все типы регистрируются точными именами MedicalIcons.V21.Images.ImageBackend, PreviewRenderer и PreviewSurface. Тестовый api внедряет create_renderer и encode_json, как описано в .d.lua.
