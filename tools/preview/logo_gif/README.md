# Logo GIF Preview

## Purpose

Builds the animated `preview/logo.gif` Workshop logo for Medical Icons V2. The GIF presents the mod as a configurable V2 update with texture pack switching, moving overlay badges, and a non-blue life-support monitor background.

## Usage

Default generation:

```powershell
python tools/preview/logo_gif/build_logo_gif.py
```

Write to a separate file:

```powershell
python tools/preview/logo_gif/build_logo_gif.py --output preview/logo_v2.gif
```

Validate inputs without writing:

```powershell
python tools/preview/logo_gif/build_logo_gif.py --dry-run
```

## Options

- `--output`: Output GIF path. Defaults to `preview/logo.gif`.
- `--dry-run`: Validate required source images and print the planned output path without writing.
- `-h`, `--help`: Show CLI help.

## Inputs And Outputs

The script reads fonts from `source/fonts`, item icons from `source/texturepacks`, and overlay images from `source/overlaypacks`.

The default output is `preview/logo.gif`.

## Notes

The generated GIF keeps the existing Workshop logo dimensions: `268x268`, 72 frames, 50 ms per frame.
