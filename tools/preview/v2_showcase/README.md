# V2 Showcase Previews

## Purpose

Builds the 1920x1080 Workshop preview PNGs for Medical Icons V2. The previews present the default texture pack, status icon overlays, vanilla item overlays, and the configurable in-game menu in one shared visual style.

## Usage

Default generation:

```powershell
python tools/preview/v2_showcase/build_v2_showcase.py
```

Write to a separate directory:

```powershell
python tools/preview/v2_showcase/build_v2_showcase.py --output-dir preview/v2
```

Validate inputs without writing:

```powershell
python tools/preview/v2_showcase/build_v2_showcase.py --dry-run
```

## Options

- `--output-dir`: Output directory for generated PNG files. Defaults to `preview`.
- `--dry-run`: Validate required source assets and print planned output paths without writing files.
- `-h`, `--help`: Show CLI help.

## Inputs And Outputs

The script reads item icons from `source/texturepacks/default`, overlay images and item mappings from `source/overlaypacks/status_icons` and `source/overlaypacks/vanilla`, and fonts from `source/fonts`.

Default outputs:

- `preview/01_default_texture_pack.png`
- `preview/02_status_icon_overlays.png`
- `preview/03_vanilla_overlays.png`
- `preview/04_configurable_menu.png`

## Notes

The generated images are static 1920x1080 PNGs intended for Steam Workshop screenshots/previews.
