---
name: barotrauma-csharp-bridge
description: Use for Barotrauma LuaCs modding when Lua runtime code calls custom C# plugin helpers, registers C# types with LuaUserData, passes DTOs between Lua and C#, exposes Lua-friendly C# factory methods, handles returned C# userdata, or designs logging/errors around the Lua-to-C# bridge.
---

# Barotrauma C# Bridge

Use this skill for LuaCs code that crosses from Lua into custom C# plugin files under `CSharp/`.

## Core Pattern

Keep the public Lua library small and explicit:

```lua
local lib = assert(loadfile(LUA_PATH .. "/some_csharp_lib/init.lua"))(MOD_PATH, LUA_PATH, log)
lib.init()
local result, err = lib.some_method(request)
```

Do not return a factory table that must be followed by `.new()` unless the library truly needs multiple independent instances.

## Type Registration

- Register every custom C# type that Lua calls directly.
- Register every custom C# DTO type that C# returns to Lua.
- Register nested DTO result types too, not just the top-level result.
- Use `LuaUserData.CreateStatic(type_name)` only for static helpers or types with explicit static Lua-facing factory methods.

Typical bridge module:

```lua
local helper = LuaUserData.CreateStatic("MyMod.SomeHelper")
local dto = LuaUserData.CreateStatic("MyMod.SomeRequest")
LuaUserData.RegisterType("MyMod.SomeResult")
LuaUserData.RegisterType("MyMod.SomeNestedResult")
```

## DTO Rules

- Do not rely on automatic Lua table to custom C# DTO conversion.
- Do not assume `CreateUserDataFromType` or `CreateUserDataFromDescriptor` will map arbitrary Lua tables into custom DTO classes.
- For every DTO that Lua must create, expose an explicit C# static factory named `init`.
- `init` is not a constructor; it is a normal public static C# method chosen as the Lua-facing factory.
- Only add `init` for DTOs that Lua creates. Returned-only DTOs do not need `init`.

Good:

```csharp
public sealed class SomeCoords
{
    public int X { get; set; }
    public int Y { get; set; }

    public static SomeCoords init(int x, int y)
    {
        return new SomeCoords { X = x, Y = y };
    }
}
```

For composed DTOs, prefer accepting already-created DTOs:

```csharp
public static SomeRequest init(SomeCoords size, SomeCoords position)
{
    return new SomeRequest(size, position);
}
```

Then in Lua:

```lua
local size = Coords.init(width, height)
local position = Coords.init(x, y)
local request = Request.init(size, position)
```

## API Shape

Keep C# helper methods domain-shaped. Do not flatten the main helper method into a long primitive argument list just to satisfy LuaCs.

Good:

```csharp
public static SomeResult Calculate(SomeRequest request)
```

Use primitive-heavy signatures only inside Lua-facing DTO factories such as `Coords.init(x, y)`.

## Error Handling

Wrap Lua-to-C# calls in `pcall` and normalize failures into a stable Lua error table.

Prefer C# exceptions with public `Code` and inherited `Message`:

```csharp
public sealed class SomeBridgeException : Exception
{
    public string Code { get; private set; }
}
```

In Lua, read `cause.Code` and `cause.Message` defensively with `pcall`; field access on userdata can throw.

## Logging

Use a child logger prefix for bridge logs when the project logger supports it:

```lua
local bridge_log = log:withPrefix("C# bridge")
```

Use one message shape at every log level:

```text
[overlay_calculator.calculate] request
[overlay_calculator.calculate] ok
[overlay_calculator.calculate] fail code=... message=...
```

Do not include full C# namespaces in routine log targets when the logger prefix already identifies the mod.
Do not hard-code one project's namespace in reusable bridge code or documentation; use the current mod's namespace or configurable type names.

## Validation Checklist

- Lua library exposes `init()` and operation methods directly.
- `init()` registers all custom input and output DTO types.
- Lua-created DTOs have C# `public static init(...)` factories.
- Returned DTOs and nested result DTOs are registered even when Lua never creates them.
- Main C# helper keeps a domain DTO signature.
- Lua wrapper catches C# calls with `pcall` and logs `request`, `ok`, and `fail`.
- Run the project Lua formatter and linter after changes.
