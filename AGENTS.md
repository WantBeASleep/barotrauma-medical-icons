# Project Notes

## Overview
This project is a Barotrauma local client-side only mod named `Medical Icons` working through the LuaCs bridge.

## Project Layout
The project is structured as a normal Lua mod workspace.

Runtime and publishing files:

- `filelist.xml` - root Barotrauma mod descriptor.
- `workshop_description_en.bbcode` - English Steam Workshop description, similar to a Workshop-facing README.
- `workshop_description_ru.bbcode` - Russian Steam Workshop description, similar to a Workshop-facing README.
- `Lua/Autorun` - LuaCs autorun entrypoints.
- `Lua/limanchel/medical_icons` - main Lua module namespace.
- `assets` - generated runtime atlases and other assets loaded by the mod.

Development and source areas:

- `source/texturepacks` - item texturepacks, basetexture sources, and final per-item texture inputs.
- `source/status_icons` - status icon source PNGs.
- `source/fonts` - fonts used by preview/generation scripts.
- `source/paint_dotnet` - paint.net working files.
- `preview/source` - source images for preview generation.
- `tools/build_assets` - asset build and validation scripts.
- `tools/lualint` - Lua lint wrapper around the project-local Selene binary.
- `tools/luafmt` - Lua formatting wrapper around the project-local StyLua binary.
- `bin` - project-local helper executables such as Selene and StyLua.
- `preview` - generated development and Workshop preview images.

## Build Workflow
The canonical asset build command is:

```powershell
python tools/build_assets/build_assets.py
```

The asset build validates source item and overlay assets, then writes generated runtime assets under `assets`. It does not format or lint Lua code.

Run the asset build workflow when a change affects generated runtime assets: item icons/sprites under `source/texturepacks/*/*/items/*`, overlay source files under `source/overlaypacks`, atlas packing behavior, or asset build scripts.

To build the whole project, run the asset build, then format and lint Lua code:

```powershell
python tools/build_assets/build_assets.py
python tools/luafmt/luafmt.py
python tools/lualint/lualint.py
```

## Lua Format

The canonical Lua format command is:

```powershell
python tools/luafmt/luafmt.py
```

Run the Lua format workflow after changing Lua runtime files under `Lua`, StyLua configuration files such as `.stylua.toml` or `.styluaignore`, or formatting helper scripts under `tools/luafmt`. Generated Lua data under `Lua/limanchel/medical_icons/generated` is excluded from formatting.

## Lua Lint
The canonical Lua lint command is:

```powershell
python tools/lualint/lualint.py
```

Run the Lua lint workflow after changing Lua runtime files under `Lua`, Selene configuration files such as `selene.toml`, `selene_std_luacs_client.yml`, or `selene_std_luacs_server.yml`, or lint helper scripts under `tools/lualint`.

## Project Contracts and Invariants
Code in this project must preserve existing contracts instead of weakening them.

Before changing or writing code, infer the contract from the nearest authoritative source: existing call sites, constructor signatures, type annotations, C# bridge signatures, generated schemas, config shape, and neighboring modules. Treat that contract as binding.

Do not make code more permissive, more optional, or more self-healing than the established contract requires. Do not add fallback behavior, implicit defaults, dependency creation, type widening, coercion, sanitization, or error suppression just to make invalid states continue executing.

Required values must stay required. Optional values must be optional only when the surrounding code explicitly models and handles absence as a valid state.

Dependencies must come from the place where the architecture says they come from. If a module is constructed with its dependencies, missing dependencies are wiring errors to fix at the caller/composition boundary, not inside the callee.

Type annotations must describe the real contract, not hypothetical runtime accidents. If an external API or bridge requires a value, annotate and pass that value as required unless there is an explicit adapter layer that handles absence before the call.

Invalid states should fail loudly during development. Prefer preserving the invariant and fixing the source of bad data over adding local recovery logic that hides the violation.

When unsure whether a value may be absent, malformed, out of range, or owned by the current module, inspect the existing code path. If the contract is still unclear, ask instead of inventing a fallback.

## Agent Guidelines
- Agents must never create git commits in this repository.
- Keep Lua runtime code under `Lua`, preserving the `limanchel/medical_icons` namespace required by the LuaCs loading layout.
- Store generated Lua files under `Lua/limanchel/medical_icons/generated`.
- Store generated runtime atlases directly under `assets`.
- Keep source assets under `source`, scripts under `tools`, and generated previews under `preview`.
- Any written code must include comments, and Lua code must also include annotations.
- Scripts must not hard-code absolute paths. Compute paths from the current script, project root, or known Barotrauma directory structure.
- Scripts must not depend on external files outside the Barotrauma install/project tree. If a script needs support files such as fonts, images, templates, or references, copy those files into the appropriate project folder and load them from there.
