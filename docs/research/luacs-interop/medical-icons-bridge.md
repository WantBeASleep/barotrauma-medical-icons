# Мост Lua и C# в Medical Icons

Статический разбор Workshop-пакета 3748775860 от 2026-10-30. Версии и границы исследования — в [отчёте](report.md).

## 1. Собственные вложенные DTO и фабрики

**QoL - Medical icons, 3748775860.**

- Lua: `Lua/limanchel/medical_icons/csharp/overlay_calculator/csharp_bridge.lua:65`, `csharp_bridge.init`: регистрация calculator/coords/request, а также returned-only rect/result; `CreateStatic`.
- Lua: `.../overlay_calculator/init.lua:67`, `create_csharp_request`: создаёт три coords через `.init`, затем request; `calculate:89` вызывает `Calculate` внутри pcall.
- C#: `CSharp/Client/OverlayCalculator/OverlayCalculator.cs:23–113`, классы `OverlayCalculatorCoords`, `OverlayCalculatorRequest`, `OverlayCalculatorResult`; `Calculate:162` валидирует, считает оси, возвращает вложенные result DTO.

**Пример:** связанные сокращённые фрагменты:

```lua
local container_size = descriptors.csharp_coords.init(request.ContainerSize.X, request.ContainerSize.Y)
-- Созданы также content_size и desired_position.
return descriptors.csharp_request_dto.init(container_size, content_size, desired_position)
-- Затем descriptors.csharp_calculator.Calculate(csharp_request).
```

```csharp
public static OverlayCalculatorCoords init(int x, int y)
{
    return new OverlayCalculatorCoords(x, y);
}
// Calculate(OverlayCalculatorRequest request) возвращает
// new OverlayCalculatorResult(new OverlayCalculatorRect(...), new OverlayCalculatorCoords(...)).
```

Задача: перенести расчёт геометрии в C#, оставив Lua понятный контракт. Механизм: registered userdata и обычные static factories/methods ([P1](../../../.codex/skills/luacs-interop/references/sources.md#p1), [M3](../../../.codex/skills/luacs-interop/references/sources.md#m3), [M7](../../../.codex/skills/luacs-interop/references/sources.md#m7)). Достоинство — типизированная граница и регистрация результатов; цена — поддержка Lua-адаптера и аннотаций. `init` явно определён модом; требование платформы из этого не следует. Применимость зависит от включённого клиентского C# и точных имён типов; `Plugin.cs` использует новый `Barotrauma.LuaCs.IAssemblyPlugin`.

## 2. Вложенные массивы DTO с явным CLR-типом

**Тот же Medical Icons, 3748775860**, другой сценарий той же кодовой базы, не независимое подтверждение популярности.

- Lua: `.../atlas_composer/csharp_bridge.lua:99–179`: регистрирует System.Type, берёт `descriptor.Type`, создаёт static wrappers.
- Lua: `.../atlas_composer/dto_factory.lua:29–31`: `create_csharp_array`; `create_overlay_apply:45`, `create_overlay_pack_operation:88`, `create_overlay_pack_operations:115` последовательно создают элементы и обёртки двух уровней.
- Lua: `.../atlas_composer/init.lua:68–75`: передаёт готовые operations в C#.
- C#: `CSharp/Client/AtlasComposer/AtlasComposer.cs:29–117`: `AtlasOverlayPackOperation.Overlays : AtlasOverlayApply[]`, собственные фабрики `init`; `Compose:126` принимает `AtlasOverlayPackOperation[]`, далее `ComposeInner` проверяет операции.

**Пример:** ключевая граница:

```lua
return LuaUserData.CreateUserDataFromType(values, element_type:MakeArrayType())
-- После сборки:
-- descriptors.csharp_composer.Compose(input_atlas_path, output_storage_path, csharp_operations)
```

```csharp
public static int Compose(string inputAtlasPath, string outputStoragePath,
    AtlasOverlayPackOperation[] operations)
```

Механизм: `ToObject(Type)` + userdata с descriptor ([P1](../../../.codex/skills/luacs-interop/references/sources.md#p1), [M8](../../../.codex/skills/luacs-interop/references/sources.md#m8)). Плюс — тип сохранён до binder; ограничение — копирование контейнеров и доступность System.Type. Для этой конкретной non-params typed signature плотная table из DTO также поддерживается runtime; использование обёртки в моде не доказывает её обязательность. Для object/params это различие существенно. Сам рендеринг атласа здесь не выполнялся.
