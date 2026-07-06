---
name: barotrauma-csharp-bridge
description: Use for Barotrauma LuaCs modding when Lua runtime code interacts with custom C# plugin helpers, registers C# types with LuaUserData, creates Lua-facing C# DTOs, converts DTO arrays, or designs C# helper method signatures for LuaCs interop.
---

# Barotrauma C# Bridge

Use this skill only for LuaCs interaction details at the Lua `<->` C# boundary.
Use `$barotrauma-code-style` for Lua module structure, dependencies,
initialization, error handling, logging shape, annotations, and general code
style.

## Type Registration

- Register every custom C# type that Lua calls directly.
- Register every custom C# DTO type that C# returns to Lua.
- Register nested DTO result types too, not just the top-level result.
- Use `LuaUserData.CreateStatic(type_name)` only for static helpers or types with explicit static Lua-facing factory methods.

Example:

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

## DTO Arrays

When C# expects an array of custom DTOs, build a real C# array before calling the helper.

Register the DTO type and keep the returned descriptor:

```lua
local item_descriptor = LuaUserData.RegisterType("MyMod.SomeItem")
```

Create DTO userdata values through the DTO's C# `init(...)` factory, then put them in a dense Lua array-style table:

```lua
local items = {}
items[1] = SomeItem.init(...)
items[2] = SomeItem.init(...)
```

Create the CLR array type from the descriptor and convert the Lua table to userdata with that array type:

```lua
local item_type = item_descriptor.Type
local item_array_type = item_type:MakeArrayType()
local item_array = LuaUserData.CreateUserDataFromType(items, item_array_type)
```

Pass the converted array to C#:

```lua
SomeHelper.Process(item_array)
```

- Do not use `LuaUserData.GetType(...)` for this array conversion path; it can conflict with normal userdata `.GetType()` calls.
- Call `MakeArrayType` with `:`, not `.`.
- The source Lua table must be a dense array with integer indexes `1..n` and no holes.
- The array elements should already be C# DTO userdata created through explicit C# factories; do not rely on automatic Lua table to DTO conversion inside the array.

## API Shape

Keep C# helper methods domain-shaped. Do not flatten the main helper method into a long primitive argument list just to satisfy LuaCs.

Good:

```csharp
public static SomeResult Calculate(SomeRequest request)
```

Use primitive-heavy signatures only inside Lua-facing DTO factories such as `Coords.init(x, y)`.

## Logging

Use a `C# bridge` child logger prefix for logs related to Lua `<->` C# interop.
