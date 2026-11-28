from __future__ import annotations

import argparse
import json
import math
import shutil
import sys
import tempfile
from dataclasses import dataclass
from pathlib import Path

SCRIPT_DIR = Path(__file__).resolve().parent


def find_project_root() -> Path:
    for path in [SCRIPT_DIR, *SCRIPT_DIR.parents]:
        if (path / "filelist.xml").is_file():
            return path
    raise BuildError("Не найден корень проекта с filelist.xml")


PACK_INDEX_NAME = "index.json"
ITEM_ATLAS_NAME = "item_atlas.json"
OVERLAY_ATLAS_NAME = "overlay_atlas.json"
ITEM_OVERLAYS_DIR_NAME = "item_overlays"
ICON_SIZE = 64


@dataclass(frozen=True)
class ItemAsset:
    identifier: str
    texture: str
    icon_path: Path
    sprite_path: Path
    icon_size: tuple[int, int]
    sprite_size: tuple[int, int]


@dataclass(frozen=True)
class AtlasEntry:
    identifier: str
    source: Path
    x: int
    y: int
    width: int
    height: int


class BuildError(ValueError):
    """Ожидаемая ошибка входных данных или безопасной записи."""


class RollbackError(BuildError):
    """Откат не завершён; резервный каталог необходимо сохранить."""


class RussianParser(argparse.ArgumentParser):
    """Русские стандартные подписи без изменения внутренних функций argparse."""

    def format_usage(self):
        return super().format_usage().replace("usage:", "Использование:", 1)

    def format_help(self):
        return super().format_help().replace("usage:", "Использование:", 1)

    def error(self, message):
        self.print_usage(sys.stderr)
        self.exit(2, f"Ошибка аргументов: {message}\n")


def parse_args(argv: list[str] | None = None) -> argparse.Namespace:
    parser = RussianParser(
        description="Сборка атласов Medical Icons из source в assets.",
        epilog=("Примеры: python tools/build_assets/build_assets.py --dry-run; "
                "python tools/build_assets/build_assets.py --assets-dir ./проверка --clean. "
                "Пути по умолчанию отсчитываются от проекта, пользовательские — от текущего каталога. "
                "Повторный запуск заменяет сгенерированные файлы; --clean также убирает устаревшие файлы паков."),
        add_help=False,
    )

    options = parser.add_argument_group("Параметры")
    options.add_argument("-h", "--help", action="help", help="Показать эту справку и выйти.")
    for flag, default, purpose in [
        ("texturepacks", "source/texturepacks", "Каталог исходных текстурпаков"),
        ("overlaypacks", "source/overlaypacks", "Каталог исходных оверлеев"),
        ("assets", "assets", "Выходной каталог"),
    ]:
        options.add_argument(f"--{flag}-dir", type=Path, metavar="КАТАЛОГ", help=f"{purpose}. По умолчанию: {default}.")
    options.add_argument("--sprite-atlas-width", type=int, default=512, metavar="ПИКСЕЛИ",
                        help="Положительная ширина атласа спрайтов с округлением вверх до 4. По умолчанию: 512.")
    options.add_argument("--overlay-atlas-width", type=int, default=512, metavar="ПИКСЕЛИ",
                        help="Положительная ширина атласа оверлеев с округлением вверх до 4. По умолчанию: 512.")
    options.add_argument("--clean", action="store_true",
                        help="Заменить целиком только генерируемые texturepacks/ и overlaypacks/.")
    options.add_argument("--dry-run", action="store_true",
                        help="Проверить все входы и показать план без изменения файлов и каталогов.")
    options.add_argument("--verbose", action="store_true", help="Показать подробные итоги по пакам.")
    return parser.parse_args(argv)


def rel(path: Path) -> str:
    return str(path).replace("\\", "/")


def fail(message: str) -> None:
    raise BuildError(message)


def warn(message: str) -> None:
    print(f"Предупреждение: {message}")


def atlas_dimension(value: int) -> int:
    return max(4, math.ceil(value / 4) * 4)


def image_size(path: Path) -> tuple[int, int]:
    try:
        from PIL import Image
    except ModuleNotFoundError:
        fail("Не найден Pillow 13.0.0. Установите: python -m pip install --target _vendor Pillow==13.0.0")

    with Image.open(path) as image:
        image.load()
        return image.size


def ensure_dirs(args: argparse.Namespace) -> None:
    missing = [
        rel(path)
        for path in [args.texturepacks_dir, args.overlaypacks_dir]
        if not path.is_dir()
    ]
    if missing:
        fail(f"Отсутствуют обязательные каталоги: {', '.join(missing)}")


def discover_texturepack_items(texturepack_dir: Path) -> list[ItemAsset]:
    items: list[ItemAsset] = []
    seen: dict[str, Path] = {}

    for texture_dir in sorted(path for path in texturepack_dir.iterdir() if path.is_dir()):
        items_dir = texture_dir / "items"
        if not items_dir.is_dir():
            continue

        for item_dir in sorted(path for path in items_dir.iterdir() if path.is_dir()):
            identifier = item_dir.name
            if identifier in seen:
                fail(f"Повторный предмет '{identifier}' in {rel(seen[identifier])} и {rel(item_dir)}")
            seen[identifier] = item_dir

            icon_path = item_dir / "icon.png"
            sprite_path = item_dir / "sprite.png"
            if not icon_path.is_file():
                fail(f"Отсутствует icon.png для '{identifier}' в {rel(item_dir)}")
            if not sprite_path.is_file():
                fail(f"Отсутствует sprite.png для '{identifier}' в {rel(item_dir)}")

            icon_size = image_size(icon_path)
            if icon_size[0] <= 0 or icon_size[1] <= 0:
                fail(f"{rel(icon_path)} имеет недопустимый размер {icon_size[0]}x{icon_size[1]}")
            if icon_size != (ICON_SIZE, ICON_SIZE):
                warn(
                    f"{rel(icon_path)} имеет размер {icon_size[0]}x{icon_size[1]}; "
                    f"размер будет изменён до {ICON_SIZE}x{ICON_SIZE} в icons.png"
                )

            sprite_size = image_size(sprite_path)
            if sprite_size[0] <= 0 or sprite_size[1] <= 0:
                fail(f"{rel(sprite_path)} имеет недопустимый размер {sprite_size[0]}x{sprite_size[1]}")

            items.append(
                ItemAsset(
                    identifier=identifier,
                    texture=texture_dir.name,
                    icon_path=icon_path,
                    sprite_path=sprite_path,
                    icon_size=icon_size,
                    sprite_size=sprite_size,
                )
            )

    if not items:
        fail(f"Не найдены каталоги предметов в {rel(texturepack_dir)}")
    return items


def discover_texturepacks(texturepacks_dir: Path) -> dict[str, list[ItemAsset]]:
    texturepacks: dict[str, list[ItemAsset]] = {}
    for texturepack_dir in sorted(path for path in texturepacks_dir.iterdir() if path.is_dir()):
        texturepacks[texturepack_dir.name] = discover_texturepack_items(texturepack_dir)
    if not texturepacks:
        fail(f"Не найдены текстурпаки в {rel(texturepacks_dir)}")
    return texturepacks


def build_icon_atlas(items: list[ItemAsset]) -> tuple[object, list[AtlasEntry]]:
    from PIL import Image

    columns = math.ceil(math.sqrt(len(items)))
    rows = math.ceil(len(items) / columns)
    atlas = Image.new("RGBA", (atlas_dimension(columns * ICON_SIZE), atlas_dimension(rows * ICON_SIZE)), (0, 0, 0, 0))
    entries: list[AtlasEntry] = []

    for index, item in enumerate(items):
        x = index % columns * ICON_SIZE
        y = index // columns * ICON_SIZE
        with Image.open(item.icon_path) as source:
            icon = source.convert("RGBA")
            if icon.size != (ICON_SIZE, ICON_SIZE):
                icon = icon.resize((ICON_SIZE, ICON_SIZE), Image.Resampling.LANCZOS)
            atlas.alpha_composite(icon, (x, y))
        entries.append(AtlasEntry(item.identifier, item.icon_path, x, y, ICON_SIZE, ICON_SIZE))

    return atlas, entries


def build_shelf_atlas(images: list[tuple[str, Path, tuple[int, int]]], atlas_width: int) -> tuple[object, list[AtlasEntry]]:
    from PIL import Image

    if atlas_width <= 0:
        fail("Ширина атласа должна быть больше 0")

    atlas_width = atlas_dimension(atlas_width)
    x = 0
    y = 0
    row_height = 0
    entries: list[AtlasEntry] = []

    for identifier, path, (width, height) in images:
        if width > atlas_width:
            fail(f"{rel(path)} шире атласа ({width} > {atlas_width})")
        if x > 0 and x + width > atlas_width:
            x = 0
            y += row_height
            row_height = 0
        entries.append(AtlasEntry(identifier, path, x, y, width, height))
        x += width
        row_height = max(row_height, height)

    atlas_height = atlas_dimension(y + row_height)
    atlas = Image.new("RGBA", (atlas_width, atlas_height), (0, 0, 0, 0))
    for entry in entries:
        with Image.open(entry.source) as source:
            atlas.alpha_composite(source.convert("RGBA"), (entry.x, entry.y))

    return atlas, entries


def build_sprite_atlas(items: list[ItemAsset], atlas_width: int) -> tuple[object, list[AtlasEntry]]:
    images = [(item.identifier, item.sprite_path, item.sprite_size) for item in items]
    return build_shelf_atlas(images, atlas_width)


def item_atlas_rows(
    items: list[ItemAsset],
    icon_entries: list[AtlasEntry],
    sprite_entries: list[AtlasEntry],
) -> list[dict[str, str | int]]:
    icons = {entry.identifier: entry for entry in icon_entries}
    sprites = {entry.identifier: entry for entry in sprite_entries}
    rows: list[dict[str, str | int]] = []

    for item in items:
        icon = icons[item.identifier]
        sprite = sprites[item.identifier]
        rows.append(
            {
                "item": item.identifier,
                "texture": item.texture,
                "icon_x": icon.x,
                "icon_y": icon.y,
                "icon_width": icon.width,
                "icon_height": icon.height,
                "sprite_x": sprite.x,
                "sprite_y": sprite.y,
                "sprite_width": sprite.width,
                "sprite_height": sprite.height,
            }
        )
    return rows


def atlas_entry_rows(entries: list[AtlasEntry]) -> list[dict[str, int | str]]:
    return [
        {
            "overlay": entry.identifier,
            "x": entry.x,
            "y": entry.y,
            "width": entry.width,
            "height": entry.height,
        }
        for entry in sorted(entries, key=lambda item: item.identifier)
    ]


def write_rows_json(path: Path, rows: list[dict[str, str | int]], dry_run: bool) -> None:
    if dry_run:
        print(f"План: записать {rel(path)} ({len(rows)} строк)")
        return

    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(rows, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    print(f"Записано {rel(path)} ({len(rows)} строк)")


def write_name_list_json(path: Path, names: list[str], dry_run: bool) -> None:
    if dry_run:
        print(f"План: записать {rel(path)} ({len(names)} имён)")
        return

    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8") as handle:
        json.dump(names, handle, ensure_ascii=False, indent=2)
        handle.write("\n")
    print(f"Записано {rel(path)} ({len(names)} имён)")


def save_atlas(path: Path, atlas: object, dry_run: bool) -> None:
    width = getattr(atlas, "width")
    height = getattr(atlas, "height")
    if dry_run:
        print(f"План: записать {rel(path)} ({width}x{height})")
        return

    path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(path)
    print(f"Записано {rel(path)} ({width}x{height})")


def build_texturepacks(args: argparse.Namespace, texturepacks: dict[str, list[ItemAsset]]) -> None:
    out_root = args.assets_dir / "texturepacks"
    texturepack_index = sorted(texturepacks)
    write_name_list_json(out_root / PACK_INDEX_NAME, texturepack_index, args.dry_run)

    for name, items in texturepacks.items():
        out_dir = out_root / name
        icon_atlas, icon_entries = build_icon_atlas(items)
        sprite_atlas, sprite_entries = build_sprite_atlas(items, args.sprite_atlas_width)
        rows = item_atlas_rows(items, icon_entries, sprite_entries)

        save_atlas(out_dir / "icons.png", icon_atlas, args.dry_run)
        save_atlas(out_dir / "sprites.png", sprite_atlas, args.dry_run)
        write_rows_json(out_dir / ITEM_ATLAS_NAME, rows, args.dry_run)

        if args.verbose:
            print(f"Собран текстурпак '{name}' с {len(items)} предметами")
        icon_atlas.close()
        sprite_atlas.close()


def read_item_overlays(path: Path) -> list[dict[str, str]]:
    with path.open("r", encoding="utf-8-sig") as handle:
        data = json.load(handle)
    if not isinstance(data, list):
        fail(f"JSON привязок оверлеев должен содержать массив: {rel(path)}")

    rows: list[dict[str, str]] = []
    for index, item in enumerate(data, start=1):
        if not isinstance(item, dict):
            fail(f"Запись {index} привязок оверлеев должна быть объектом в {rel(path)}")
        overlay = item.get("overlay")
        target_item = item.get("item")
        if not isinstance(overlay, str) or not isinstance(target_item, str):
            fail(f"Запись {index} должна содержать строки overlay,item в {rel(path)}")
        if overlay != overlay.strip() or target_item != target_item.strip():
            fail(f"Запись {index} содержит пробелы вокруг overlay или item в {rel(path)}")
        if not overlay or not target_item:
            fail(f"Запись {index} содержит пустые overlay или item в {rel(path)}")
        rows.append({"overlay": overlay, "item": target_item})
    return rows


def validate_item_overlays(
    item_overlays_path: Path,
    overlay_ids: set[str],
    texturepacks: dict[str, list[ItemAsset]],
) -> None:
    texturepack_name = item_overlays_path.stem
    if texturepack_name not in texturepacks:
        fail(f"{rel(item_overlays_path)} ссылается на неизвестный текстурпак '{texturepack_name}'")

    item_ids = {item.identifier for item in texturepacks[texturepack_name]}
    used: set[str] = set()
    for row in read_item_overlays(item_overlays_path):
        if row["item"] in used:
            fail(f"{rel(item_overlays_path)} содержит повторную привязку предмета '{row['item']}'")
        used.add(row["item"])
        if row["overlay"] not in overlay_ids:
            fail(f"{rel(item_overlays_path)} ссылается на неизвестный оверлей '{row['overlay']}'")
        if row["item"] not in item_ids:
            fail(f"{rel(item_overlays_path)} ссылается на неизвестный предмет '{row['item']}'")


def discover_overlay_pngs(overlays_dir: Path) -> list[tuple[str, Path, tuple[int, int]]]:
    if not overlays_dir.is_dir():
        fail(f"Отсутствует каталог оверлеев: {rel(overlays_dir)}")

    overlays: list[tuple[str, Path, tuple[int, int]]] = []
    for path in sorted(overlays_dir.glob("*.png")):
        overlays.append((path.stem, path, image_size(path)))
    if not overlays:
        fail(f"Не найдены PNG оверлеев в {rel(overlays_dir)}")
    return overlays


def copy_file(source: Path, destination: Path, dry_run: bool) -> None:
    if dry_run:
        print(f"План: скопировать {rel(source)} -> {rel(destination)}")
        return

    destination.parent.mkdir(parents=True, exist_ok=True)
    shutil.copy2(source, destination)
    print(f"Скопировано {rel(source)} -> {rel(destination)}")


def copy_item_overlays(source_dir: Path, destination_dir: Path, dry_run: bool) -> None:
    if not source_dir.is_dir():
        fail(f"Отсутствует каталог привязок оверлеев: {rel(source_dir)}")

    item_overlays_files = sorted(source_dir.glob("*.json"))
    if not item_overlays_files:
        fail(f"Не найдены JSON привязок оверлеев в {rel(source_dir)}")

    for source in item_overlays_files:
        copy_file(source, destination_dir / source.name, dry_run)


def validate_item_overlays_coverage(source_dir: Path, texturepacks: dict[str, list[ItemAsset]]) -> list[Path]:
    if not source_dir.is_dir():
        fail(f"Отсутствует каталог привязок оверлеев: {rel(source_dir)}")

    item_overlays_files = sorted(source_dir.glob("*.json"))
    actual = {path.stem for path in item_overlays_files}
    expected = set(texturepacks)

    missing = sorted(expected - actual)
    unknown = sorted(actual - expected)
    if missing:
        fail(f"{rel(source_dir)} не содержит привязки оверлеев: {', '.join(missing)}")
    if unknown:
        fail(f"{rel(source_dir)} содержит привязки неизвестных текстурпаков: {', '.join(unknown)}")

    return item_overlays_files


def build_overlaypacks(args: argparse.Namespace, texturepacks: dict[str, list[ItemAsset]]) -> None:
    out_root = args.assets_dir / "overlaypacks"
    overlaypack_dirs = sorted(
        path for path in args.overlaypacks_dir.iterdir() if path.is_dir()
    )
    if not overlaypack_dirs:
        fail(f"Не найдены наборы оверлеев в {rel(args.overlaypacks_dir)}")
    overlaypack_index = [path.name for path in overlaypack_dirs]

    write_name_list_json(out_root / PACK_INDEX_NAME, overlaypack_index, args.dry_run)

    for overlaypack_dir in overlaypack_dirs:
        name = overlaypack_dir.name
        overlays = discover_overlay_pngs(overlaypack_dir / "overlays")
        overlay_ids = {identifier for identifier, _, _ in overlays}
        item_overlays_dir = overlaypack_dir / ITEM_OVERLAYS_DIR_NAME
        for item_overlays_path in validate_item_overlays_coverage(item_overlays_dir, texturepacks):
            validate_item_overlays(item_overlays_path, overlay_ids, texturepacks)

        atlas, entries = build_shelf_atlas(overlays, args.overlay_atlas_width)
        out_dir = out_root / name
        save_atlas(out_dir / "atlas.png", atlas, args.dry_run)
        write_rows_json(out_dir / OVERLAY_ATLAS_NAME, atlas_entry_rows(entries), args.dry_run)
        copy_item_overlays(item_overlays_dir, out_dir / ITEM_OVERLAYS_DIR_NAME, args.dry_run)

        if args.verbose:
            print(f"Собран набор оверлеев '{name}' с {len(entries)} оверлеями")
        atlas.close()


def validate_output_paths(args: argparse.Namespace) -> None:
    """Запретить выход через ссылки и пересечение с исходными каталогами."""
    root = args.assets_dir.resolve()
    for name in ("texturepacks", "overlaypacks"):
        path = root / name
        if path.resolve() != path or not path.resolve().is_relative_to(root):
            fail(f"Выходной каталог указывает за пределы assets: {path}")
        if path.exists() and not path.is_dir():
            fail(f"Вместо каталога найден файл: {path}")
        for source in (args.texturepacks_dir, args.overlaypacks_dir):
            source = source.resolve()
            if source.is_relative_to(path) or path.is_relative_to(source):
                fail(f"Выходной каталог пересекается с исходниками: {path}")


def publish(staged: Path, assets: Path, backup: Path) -> None:
    """Заменить оба генерируемых поддерева; при ошибке вернуть прежние."""
    moved: list[str] = []
    installed: list[str] = []
    try:
        for name in ("texturepacks", "overlaypacks"):
            destination = assets / name
            if destination.exists():
                destination.replace(backup / name)
                moved.append(name)
            (staged / name).replace(destination)
            installed.append(name)
    except OSError:
        try:
            for name in reversed(installed):
                shutil.rmtree(assets / name)
            for name in reversed(moved):
                (backup / name).replace(assets / name)
        except OSError as error:
            raise RollbackError(f"Не удалось завершить откат; исходные данные сохранены в {backup}: {error}") from error
        raise


def run(args: argparse.Namespace) -> None:
    """Проверить весь набор до создания временного каталога и записи."""
    project_root = find_project_root()
    vendor = str(project_root / "_vendor")
    if vendor not in sys.path:
        sys.path.insert(0, vendor)
    for name, default in (("texturepacks_dir", "source/texturepacks"),
                          ("overlaypacks_dir", "source/overlaypacks"), ("assets_dir", "assets")):
        setattr(args, name, (getattr(args, name) or project_root / default).resolve())
    if args.sprite_atlas_width <= 0 or args.overlay_atlas_width <= 0:
        fail("Ширина каждого атласа должна быть больше 0")
    ensure_dirs(args)
    validate_output_paths(args)
    texturepacks = discover_texturepacks(args.texturepacks_dir)
    # Полная композиция в памяти проверяет PNG, ширины, прямоугольники и все привязки.
    requested_dry_run = args.dry_run
    args.dry_run = True
    build_texturepacks(args, texturepacks)
    build_overlaypacks(args, texturepacks)
    if args.clean:
        for name in ("texturepacks", "overlaypacks"):
            print(f"План: заменить целиком {rel(args.assets_dir / name)}")
    if requested_dry_run:
        return
    args.dry_run = False
    args.assets_dir.parent.mkdir(parents=True, exist_ok=True)
    temporary = Path(tempfile.mkdtemp(prefix=".medical-icons-assets-", dir=args.assets_dir.parent))
    keep_backup = False
    output = args.assets_dir
    try:
        staged, backup = temporary / "new", temporary / "backup"
        staged.mkdir()
        backup.mkdir()
        if not args.clean:
            for name in ("texturepacks", "overlaypacks"):
                if (output / name).exists():
                    shutil.copytree(output / name, staged / name)
        args.assets_dir = staged
        build_texturepacks(args, texturepacks)
        build_overlaypacks(args, texturepacks)
        args.assets_dir = output
        # Проверка повторяется непосредственно перед заменой существующих данных.
        validate_output_paths(args)
        output.mkdir(parents=True, exist_ok=True)
        publish(staged, output, backup)
    except RollbackError:
        keep_backup = True
        raise
    finally:
        args.assets_dir = output
        if not keep_backup:
            shutil.rmtree(temporary)
    print(f"Готово: атласы записаны в {rel(output)}")


def main(argv: list[str] | None = None) -> int:
    args = parse_args(argv)
    previous_bytecode = sys.dont_write_bytecode
    sys.dont_write_bytecode = True
    try:
        run(args)
    except (BuildError, OSError, json.JSONDecodeError) as error:
        print(f"Ошибка: {error}", file=sys.stderr)
        return 1
    finally:
        sys.dont_write_bytecode = previous_bytecode
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
