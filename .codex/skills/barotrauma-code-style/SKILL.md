---
name: barotrauma-code-style
description: Coding style and architecture rules for Barotrauma LuaCs mods. Use when Codex writes, edits, reviews, or refactors Barotrauma mod code, especially Lua runtime modules, Lua annotations, .d.lua files, module wiring, shared lib code, C# bridge integrations, storage/logging/errors helpers, or code where contracts and dependencies must stay explicit.
---

# Barotrauma Code Style

Use this skill as the coding contract for Barotrauma LuaCs mod projects.

## Core Rule

Write code for readability first.

Prefer explicit contracts, simple structure, clear dependencies, and local cause-and-effect. Do not add clever recovery behavior, fallback logic, or permissive typing unless the existing contract explicitly requires it.

## Contracts And Invariants

- Preserve existing contracts instead of weakening them.
- Infer the contract from the nearest authoritative source before changing code: call sites, constructor signatures, Lua annotations, `.d.lua` files, C# bridge signatures, generated schemas, config shape, XML content definitions, and neighboring modules.
- Keep required values required.
- Treat optional values as optional only when the surrounding code explicitly models and handles absence as a valid state.
- Do not add fallback behavior, implicit defaults, dependency creation, type widening, coercion, sanitization, or error suppression just to let an invalid state continue executing.
- Make invalid states fail loudly during development.
- Inspect the existing code path when ownership, nullability, malformed input, or range constraints are unclear. Ask the user if the contract is still unclear.

## Comments And Annotations

- Add comments to written code.
- Use comments to explain intent, contracts, or non-obvious reasons. Do not narrate obvious statements.
- Write Lua code with annotations.
- Put all module annotations definitions in a `.d.lua` file inside the module folder.
- Prefix module types with the module name.
- For example, a `plan` class in the `overlay_calc` module must be annotated as `overlay_calc.plan`.

## Module Layout

- Put each module in its own folder.
- Name the module root file after the folder.
- Use the root file as the public loading entrypoint for the module.
- Load the module's internal files through the root file.
- Split large files into smaller files when that improves readability.
- Give each split file a clear responsibility. Do not split code so finely that reading requires constant file hopping.

Example:

```text
overlay_calc/
  overlay_calc.lua
  overlay_calc.d.lua
  plan.lua
  evaluator.lua
  storage.lua
```

## Shared Libraries

- Put modules that are libraries for multiple projects under `lib`.
- Examples include logger, storage, errors, serialization helpers, bridge adapters, and generic UI helpers.
- Add a README to every library with the main information needed to understand and reuse it.
- Do not hard-code project-specific constants in shared libraries.
- Do not put a specific mod name, project namespace, identifiers, class prefixes, storage keys, UI labels, paths, affliction ids, item ids, or other single-project values inside `lib`.
- Pass project-specific values explicitly through `init(args...)`, a constructor, or a configuration object.
- Treat a logger/storage namespace, prefix, mod id, settings key, or class name as dependency/configuration when a library needs it.
- Keep shared libraries portable between Barotrauma mods without editing library source code.
- If reusing a library in another project requires editing code inside `lib`, project-specific contract has leaked into the library.

## Loading Files

- Load Lua modules with `assert(loadfile(...))(args...)`.
- Pass only basic load-time arguments through `assert(loadfile(...))(args...)`, such as paths, a logger, shared utilities, or the loading environment.
- Pass runtime dependencies explicitly through a constructor or `init(args...)`, not through load-time arguments.
- Avoid hidden file-scope dependencies unless the architecture explicitly calls for them.

## Dependencies And Initialization

- Take dependencies from the place where the architecture says they come from.
- Treat a missing constructed dependency as a caller/composition-root wiring error.
- Do not create dependency fallbacks inside the callee.
- Use `init(args...)` when a module needs dependencies after loading.
- Prefer `init(args...)` or a constructor over a factory when no factory is needed.
- Use factories only when they genuinely simplify construction of a complex object or model multiple construction variants.

## Scope

- Avoid unnecessary file-scope variables.
- Use file-scope variables for true module constants, local helper functions, the module table, and immutable configuration.
- Do not keep a dependency in file scope only because importing it once is convenient.
- Store dependencies that belong to an instance/service as private fields on that object.
- Do not pass fundamental cross-cutting dependencies such as `logger` into every function by hand when they are part of service state.
- Store such dependencies as explicitly initialized object/module state.
- Do not make a dependency file-global when it belongs to a specific instance.

## Methods And Self

- Write object methods with `:`.
- Use `:` for functions that read or mutate object state, use object fields, or belong to an instance API.
- Do not mix `:` and `.` for the same method.
- Do not write the first `self` parameter manually for methods declared with `:`.
- Use `.` instead of `:` for pure utility functions, static/helper APIs, unbound callbacks, LuaCs/Barotrauma hook callbacks with fixed external signatures, and plain function registries.
- Annotate `.` functions with their real signature.

## Privacy

- Mark private module functions with `---@private`.
- Do not physically hide a function from consumers just to express privacy.
- Do not add closures or metatable complexity only to emulate private functions.

## Abstractions And Wrappers

- Prefer direct standard Lua operations over private wrapper functions when the wrapper only renames the operation.
- Add a wrapper only when it captures a stable module contract, removes repeated non-trivial logic, isolates an external dependency, or gives callers a meaningful domain concept.
- Do not add wrapper functions for hypothetical future changes.
- Do not wrap one standard operation, such as `error(message, 0)`, `assert(...)`, `tostring(...)`, or `table.insert(...)`, unless the wrapper changes the contract in a way that matters now.
- Remove or avoid wrappers whose body is essentially `return x(...)`, `x(...)`, or `error(...)` and whose name only restates that call.

## Mutations And References

- Avoid unnecessary references that create implicit behavior.
- Prefer direct mutation when changing an array/table element:

```lua
items[index].enabled = true
```

- Do not create an intermediate reference without a reason:

```lua
local item = items[index]
item.enabled = true
```

- Use an intermediate reference only when it improves readability, is used repeatedly in a small local block, or is needed for contract checks.
- Make it obvious that the original object is being mutated when an intermediate reference is used for mutation.

## Errors

- Do not log low-level errors as `ERROR` when that level cannot meaningfully handle them.
- Use the shared `lib/errors` library for every module error that can be represented after `errors` has been provided to the module.
- Use plain `error("message", 0)` only when the module cannot use `lib/errors` yet, such as missing or invalid `errors` during dependency loading.
- If a module can raise shared `errors.Error` values, expose a public `ERROR` table on the returned module table.
- Put only stable root-cause strings in `ERROR`; do not put dynamic messages, paths, exception text, or wrapped operation context there.
- Create root errors only from that table, for example `errors.new(file.ERROR.open_failed)`, so callers can classify failures with `errors.is(err, file.ERROR.open_failed)`.
- Put dynamic details such as paths, identifiers, operation names, and raw exception messages only in `errors.wrap(...)` context.
- Do not include dependency-loading plain string errors in `ERROR`. If the module cannot use `lib/errors` because it was not provided or is invalid, raise `error("message", 0)` and let the program fail completely.
- When a module hits an error it cannot logically handle, do not recover, suppress, log-and-continue, return `nil, err`, or invent a fallback.
- Wrap the error with the module's local operation context when useful, then propagate it upward by raising the shared error object with `error(err, 0)`.
- Create, wrap, join, and raise module errors with the shared `lib/errors` library.
- Make the final error chain read as top-level context followed by nested cause context.

Example:

```text
push apply button: save settings in storage: C# storage bridge save call: invalid path
```

- Let low-level code add concrete local context.
- Let mid-level code add operation context.
- Let top-level code decide whether to show the error, log it as error, or stop the workflow.

## Logging

- Use `log.trace` actively for logic stages.
- Trace entry into stages, selected branches, key parameters, and stage completion.
- Do not duplicate every line of code in trace logs.
- Log errors at the level that actually decides how the error is handled.
- Prefer returning contextual errors from low-level code over logging `ERROR` early.

## Readability And File Size

- Split files that become too large.
- Give each new file a clear responsibility.
- Keep the module root file focused on assembling the public API and loading internal parts.
- Make the entrypoint, types, private logic, and integrations easy to find.

## Avoid

- Do not add fallback logic "just in case."
- Do not make required contracts optional.
- Do not hide wiring errors inside callees.
- Do not widen types for hypothetical runtime accidents.
- Do not create file-scope dependencies without an architectural reason.
- Do not hard-code project-specific constants in shared libraries.
- Do not log low-level failures as `ERROR` when they should be wrapped and handled above.
- Do not create factories when plain `init(args...)` expresses the contract better.
- Do not use intermediate references for mutation when they reduce clarity.
