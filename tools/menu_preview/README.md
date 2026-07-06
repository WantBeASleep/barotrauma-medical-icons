# Menu Preview

Browser preview for the Medical Icons settings menu. It is intentionally limited
to Barotrauma-like components so the final layout can be ported back to Lua
without relying on web-only layout tricks.

## Run

Start a local server from the project root:

```powershell
python -m http.server 8765
```

Open:

```text
http://localhost:8765/tools/menu_preview/index.html
```

The app loads real generated assets from `assets/texturepacks` and
`assets/overlaypacks`, renders the same 64x64 preview plan as
`Lua/limanchel/medical_icons/menu/services/preview_renderer.lua`, and exposes a JSON
export panel for the later Lua/DSL pass.

## Constraints

- Prefer Barotrauma-compatible components: frame, layout group, text block,
  dropdown, list box, slider, button, scissor/image preview.
- Prefer relative sizes that map to `GUI.RectTransform(Vector2(...))`.
- Use fixed pixel sizes only where the Lua UI already does, such as the
  64x64 preview and 126px overlay editor rows.
- Avoid CSS grid/flex behavior that cannot be described with Barotrauma
  `GUILayoutGroup` semantics.
