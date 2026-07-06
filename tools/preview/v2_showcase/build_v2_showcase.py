from __future__ import annotations

from argparse import ArgumentParser
from dataclasses import dataclass
import json
import math
from pathlib import Path
import sys


SCRIPT_DIR = Path(__file__).resolve().parent


def find_project_root() -> Path:
    for path in [SCRIPT_DIR, *SCRIPT_DIR.parents]:
        if (path / "filelist.xml").exists():
            return path
    raise FileNotFoundError("Could not find project root marker filelist.xml")


PROJECT_ROOT = find_project_root()
VENDOR_DIR = PROJECT_ROOT / "_vendor"
if VENDOR_DIR.exists():
    sys.path.insert(0, str(VENDOR_DIR))

from PIL import Image, ImageDraw, ImageFilter, ImageFont, ImageOps


SIZE = (1920, 1080)
FONT_DIR = PROJECT_ROOT / "source" / "fonts"
TEXTUREPACK_DIR = PROJECT_ROOT / "source" / "texturepacks" / "default"
STATUS_OVERLAY_DIR = PROJECT_ROOT / "source" / "overlaypacks" / "status_icons"
VANILLA_OVERLAY_DIR = PROJECT_ROOT / "source" / "overlaypacks" / "vanilla"
OUTPUT_DIR = PROJECT_ROOT / "preview"

ACCENT = (255, 203, 108)
ACCENT_ALT = (140, 235, 159)
ACCENT_RED = (255, 108, 126)
TEXT = (244, 239, 213)
MUTED = (194, 196, 166)
PANEL = (7, 17, 18, 188)
PANEL_LINE = (135, 214, 178)


@dataclass(frozen=True)
class ItemCard:
    item: str
    label: str
    note: str = ""


DEFAULT_ITEMS = (
    ItemCard("adrenaline", "ADRENALINE", "ampoule"),
    ItemCard("antidama1", "ANTIDAMA1", "insulin syringe"),
    ItemCard("cyanide", "CYANIDE", "dart syringe"),
    ItemCard("antirad", "ANTIRAD", "vial"),
    ItemCard("hyperzine", "HYPERZINE", "pocket injector"),
    ItemCard("stabilozine", "STABILOZINE", "ampoule"),
    ItemCard("pomegrenadeextract", "POMEGRENADE", "insulin syringe"),
    ItemCard("combatstimulantsyringe", "COMBAT STIM", "pocket injector"),
)

STATUS_ITEMS = (
    ItemCard("antidama1", "INTERNAL DAMAGE"),
    ItemCard("deusizine", "VIGOR"),
    ItemCard("liquidoxygenite", "OXYGEN LOW"),
    ItemCard("antibiotics", "INFECTION"),
    ItemCard("cyanide", "POISON"),
    ItemCard("radiotoxin", "RADIATION"),
    ItemCard("huskeggs", "HUSK"),
    ItemCard("pressurestabilizer", "PRESSURE"),
)

VANILLA_ITEMS = (
    ItemCard("adrenaline", "ADRENALINE"),
    ItemCard("antibiotics", "ANTIBIOTICS"),
    ItemCard("antidama1", "ANTIDAMA1"),
    ItemCard("antirad", "ANTIRAD"),
    ItemCard("opium", "OPIUM"),
    ItemCard("stabilozine", "STABILOZINE"),
    ItemCard("hyperzine", "HYPERZINE"),
    ItemCard("sufforin", "SUFFORIN"),
)


def parse_args():
    parser = ArgumentParser(description="Build 1920x1080 Medical Icons V2 Workshop preview PNGs.")
    parser.add_argument(
        "--output-dir",
        type=Path,
        default=OUTPUT_DIR,
        help="Directory for generated PNG files. Defaults to preview.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate source assets and print planned output files without writing images.",
    )
    return parser.parse_args()


def load_font(name: str, size: int) -> ImageFont.ImageFont:
    path = FONT_DIR / name
    if path.exists():
        return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def fit_font(text: str, max_width: int, start_size: int, font_name: str = "Bangers-Regular.ttf") -> ImageFont.ImageFont:
    probe = ImageDraw.Draw(Image.new("RGB", (1, 1)))
    size = start_size
    while size > 18:
        font = load_font(font_name, size)
        box = probe.textbbox((0, 0), text, font=font, stroke_width=4)
        if box[2] - box[0] <= max_width:
            return font
        size -= 2
    return load_font(font_name, size)


def draw_text(
    draw: ImageDraw.ImageDraw,
    xy: tuple[int, int],
    text: str,
    font: ImageFont.ImageFont,
    fill: tuple[int, int, int] = TEXT,
    stroke: tuple[int, int, int] = (5, 8, 9),
    stroke_width: int = 4,
) -> None:
    draw.text(xy, text, font=font, fill=fill, stroke_width=stroke_width, stroke_fill=stroke)


def text_size(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.ImageFont, stroke_width: int = 0) -> tuple[int, int]:
    box = draw.textbbox((0, 0), text, font=font, stroke_width=stroke_width)
    return box[2] - box[0], box[3] - box[1]


def ease(value: float) -> float:
    return 0.5 - math.cos(value * math.pi) * 0.5


def draw_background() -> Image.Image:
    width, height = SIZE
    image = Image.new("RGBA", SIZE, (42, 15, 19, 255))
    draw = ImageDraw.Draw(image)

    for y in range(height):
        blend = y / height
        r = int(48 + 35 * (1 - abs(blend - 0.54)))
        g = int(17 + 18 * blend)
        b = int(22 + 11 * (1 - blend))
        draw.line((0, y, width, y), fill=(r, g, b, 255))

    for y in range(0, height, 24):
        draw.line((0, y, width, y), fill=(199, 112, 100, 18), width=2)
        draw.line((0, y + 6, width, y + 6), fill=(19, 5, 9, 34), width=2)

    radar = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    radar_draw = ImageDraw.Draw(radar)
    center = (1040, 640)
    for radius in range(170, 1160, 145):
        alpha = max(16, 70 - radius // 18)
        radar_draw.ellipse(
            (center[0] - radius, center[1] - radius, center[0] + radius, center[1] + radius),
            outline=(255, 163, 138, alpha),
            width=3,
        )
    for angle in range(0, 360, 20):
        radians = math.radians(angle)
        radar_draw.line(
            (center[0], center[1], center[0] + math.cos(radians) * 1280, center[1] + math.sin(radians) * 1280),
            fill=(255, 163, 138, 14),
            width=2,
        )
    image.alpha_composite(radar)

    shade = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    shade_draw = ImageDraw.Draw(shade)
    shade_draw.rectangle((0, 0, width, 360), fill=(8, 3, 5, 118))
    shade_draw.rectangle((0, 930, width, height), fill=(8, 3, 5, 82))
    shade_draw.rectangle((0, 0, 150, height), fill=(8, 3, 5, 52))
    image.alpha_composite(shade)
    return image


def draw_header(image: Image.Image, title: str, subtitle: str) -> None:
    header_layer = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    header_draw = ImageDraw.Draw(header_layer)
    header_draw.rounded_rectangle((60, 34, 1260, 314), radius=22, fill=(5, 7, 8, 154))
    header_draw.rectangle((0, 0, 150, 360), fill=(5, 7, 8, 84))
    image.alpha_composite(header_layer.filter(ImageFilter.GaussianBlur(1)))
    draw = ImageDraw.Draw(image)
    medical_font = fit_font("Medical Icons", 920, 112)
    v2_font = load_font("Bangers-Regular.ttf", 168)
    subtitle_font = fit_font(subtitle, 920, 58, "bahnschrift.ttf")
    draw_text(draw, (86, 48), "Medical Icons", medical_font, TEXT, stroke_width=6)
    draw_text(draw, (733, 23), "V2", v2_font, ACCENT, stroke=(60, 19, 18), stroke_width=7)
    draw_text(draw, (94, 164), title, fit_font(title, 1160, 86), (255, 233, 183), stroke=(70, 18, 22), stroke_width=6)
    draw.text((102, 257), subtitle, font=subtitle_font, fill=MUTED)
    draw.line((88, 327, 1830, 327), fill=(*ACCENT_RED, 185), width=6)
    draw.line((88, 340, 1830, 340), fill=(*ACCENT_ALT, 130), width=2)


def rounded_panel(image: Image.Image, rect: tuple[int, int, int, int], fill=PANEL, outline=PANEL_LINE, width: int = 3) -> None:
    layer = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    draw = ImageDraw.Draw(layer)
    draw.rounded_rectangle(rect, radius=24, fill=fill, outline=(*outline, 132), width=width)
    glow = Image.new("RGBA", SIZE, (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.rounded_rectangle(rect, radius=24, outline=(*outline, 55), width=8)
    image.alpha_composite(glow.filter(ImageFilter.GaussianBlur(10)))
    image.alpha_composite(layer)


def icon_path(item: str, pack: str = "default") -> Path:
    base = PROJECT_ROOT / "source" / "texturepacks" / pack
    matches = sorted(base.glob(f"*/items/{item}/icon.png"))
    if matches:
        return matches[0]
    raise FileNotFoundError(f"Could not find {pack} icon for item {item}")


def base_icon_path(shape: str) -> Path:
    path = TEXTUREPACK_DIR / shape / "base" / "icon.png"
    if not path.exists():
        raise FileNotFoundError(path)
    return path


def overlay_map(overlay_dir: Path) -> dict[str, str]:
    path = overlay_dir / "item_overlays" / "default.json"
    with path.open("r", encoding="utf-8-sig") as file:
        data = json.load(file)
    return {entry["item"]: entry["overlay"] for entry in data}


def overlay_path(overlay_dir: Path, item: str) -> Path:
    mapping = overlay_map(overlay_dir)
    overlay = mapping[item]
    path = overlay_dir / "overlays" / f"{overlay}.png"
    if not path.exists():
        raise FileNotFoundError(path)
    return path


def load_rgba(path: Path) -> Image.Image:
    if not path.exists():
        raise FileNotFoundError(path)
    return Image.open(path).convert("RGBA")


def fit_image(image: Image.Image, size: tuple[int, int]) -> Image.Image:
    return ImageOps.contain(image, size, Image.Resampling.LANCZOS)


def drop_shadow(image: Image.Image, blur: int = 18, alpha: int = 150) -> Image.Image:
    shadow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    shadow.putalpha(image.getchannel("A").filter(ImageFilter.GaussianBlur(blur)).point(lambda value: min(alpha, value)))
    return shadow


def icon_canvas(icon: Image.Image, size: int, glow: tuple[int, int, int] = ACCENT) -> Image.Image:
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(canvas)
    draw.rounded_rectangle((10, 10, size - 10, size - 10), radius=16, fill=(4, 10, 10, 172), outline=(*glow, 130), width=3)
    fitted = fit_image(icon, (int(size * 0.72), int(size * 0.72)))
    x = (size - fitted.width) // 2
    y = (size - fitted.height) // 2
    canvas.alpha_composite(drop_shadow(fitted, blur=max(6, size // 22)), (x + size // 36, y + size // 32))
    canvas.alpha_composite(fitted, (x, y))
    return canvas


def compose_overlay_icon(item: str, overlay_dir: Path, icon_size: int, overlay_scale: float, offset: tuple[int, int]) -> Image.Image:
    base = load_rgba(icon_path(item))
    overlay = load_rgba(overlay_path(overlay_dir, item))
    base_fit = fit_image(base, (icon_size, icon_size))
    result = Image.new("RGBA", (icon_size, icon_size), (0, 0, 0, 0))
    result.alpha_composite(base_fit, ((icon_size - base_fit.width) // 2, (icon_size - base_fit.height) // 2))
    overlay_size = int(icon_size * overlay_scale)
    overlay_fit = fit_image(overlay, (overlay_size, overlay_size))
    overlay_x = max(0, min(offset[0], icon_size - overlay_fit.width))
    overlay_y = max(0, min(offset[1], icon_size - overlay_fit.height))
    result.alpha_composite(overlay_fit, (overlay_x, overlay_y))
    return result


def compose_vanilla_text_overlay_icon(item: str, icon_size: int) -> Image.Image:
    base = load_rgba(icon_path(item))
    overlay = load_rgba(overlay_path(VANILLA_OVERLAY_DIR, item))
    result = Image.new("RGBA", (icon_size, icon_size), (0, 0, 0, 0))

    base_fit = fit_image(base, (int(icon_size * 0.56), int(icon_size * 0.82)))
    overlay_fit = fit_image(overlay, (int(icon_size * 0.42), int(icon_size * 0.34)))

    base_x = int(icon_size * 0.12)
    base_y = (icon_size - base_fit.height) // 2
    overlay_x = icon_size - overlay_fit.width - int(icon_size * 0.1)
    overlay_y = int(icon_size * 0.55)

    result.alpha_composite(base_fit, (base_x, base_y))
    result.alpha_composite(overlay_fit, (overlay_x, overlay_y))
    return result


def draw_item_card(image: Image.Image, xy: tuple[int, int], card: ItemCard, icon: Image.Image, size: int, accent: tuple[int, int, int]) -> None:
    x, y = xy
    panel = (x, y, x + size, y + size + 86)
    rounded_panel(image, panel, fill=(5, 13, 14, 174), outline=accent, width=2)
    canvas = icon_canvas(icon, size - 32, accent)
    image.alpha_composite(canvas, (x + 16, y + 18))
    draw = ImageDraw.Draw(image)
    label_font = fit_font(card.label, size - 36, 32, "bahnschrift.ttf")
    label_w, _ = text_size(draw, card.label, label_font)
    draw.text((x + (size - label_w) // 2, y + size + 18), card.label, font=label_font, fill=TEXT)
    if card.note:
        note_font = load_font("bahnschrift.ttf", 22)
        note_w, _ = text_size(draw, card.note, note_font)
        draw.text((x + (size - note_w) // 2, y + size + 52), card.note, font=note_font, fill=MUTED)


def draw_texture_pack_preview() -> Image.Image:
    image = draw_background()
    draw_header(
        image,
        "Default Texture Pack",
        "New readable shapes for medicine, toxins, antidotes and stimulants.",
    )
    draw = ImageDraw.Draw(image)

    shapes = ("ampoule", "vial", "dart_syringe", "insulin_syringe", "pocket_injector")
    shape_labels = ("AMPOULE", "VIAL", "DART", "INSULIN", "INJECTOR")
    for index, shape in enumerate(shapes):
        x = 170 + index * 320
        y = 390
        icon = load_rgba(base_icon_path(shape))
        card = icon_canvas(icon, 250, ACCENT if index % 2 == 0 else ACCENT_ALT)
        image.alpha_composite(card, (x, y))
        font = load_font("bahnschrift.ttf", 30)
        label_w, _ = text_size(draw, shape_labels[index], font)
        draw.text((x + (250 - label_w) // 2, y + 268), shape_labels[index], font=font, fill=TEXT)

    rounded_panel(image, (138, 760, 1782, 998), fill=(5, 13, 14, 150), outline=ACCENT_RED, width=3)
    for index, card in enumerate(DEFAULT_ITEMS):
        icon = load_rgba(icon_path(card.item))
        thumb = icon_canvas(icon, 150, ACCENT_ALT if index % 2 else ACCENT)
        x = 180 + index * 201
        y = 803
        image.alpha_composite(thumb, (x, y))
        font = fit_font(card.label, 164, 24, "bahnschrift.ttf")
        label_w, _ = text_size(draw, card.label, font)
        draw.text((x + (150 - label_w) // 2, y + 158), card.label, font=font, fill=MUTED)
    return image.convert("RGB")


def draw_overlay_showcase(
    title: str,
    subtitle: str,
    items: tuple[ItemCard, ...],
    overlay_dir: Path,
    filename_mode: str,
) -> Image.Image:
    image = draw_background()
    draw_header(image, title, subtitle)
    draw = ImageDraw.Draw(image)

    hero_items = items[:3]
    for index, item in enumerate(hero_items):
        x = 230 + index * 540
        y = 360
        if filename_mode == "status":
            icon = compose_overlay_icon(item.item, overlay_dir, 340, 0.34, (12, 10))
        else:
            icon = compose_vanilla_text_overlay_icon(item.item, 340)
        draw_item_card(image, (x, y), item, icon, 380, ACCENT if index != 1 else ACCENT_ALT)

    rounded_panel(image, (120, 852, 1800, 1030), fill=(5, 13, 14, 158), outline=ACCENT_RED, width=3)
    for index, item in enumerate(items[3:]):
        if filename_mode == "status":
            icon = compose_overlay_icon(item.item, overlay_dir, 150, 0.36, (4, 2))
        else:
            icon = compose_vanilla_text_overlay_icon(item.item, 150)
        x = 286 + index * 305
        y = 874
        image.alpha_composite(icon_canvas(icon, 128, ACCENT_ALT if index % 2 else ACCENT), (x, y))
        font = fit_font(item.label, 150, 22, "bahnschrift.ttf")
        label_w, _ = text_size(draw, item.label, font)
        draw.text((x + 64 - label_w // 2, y + 128), item.label, font=font, fill=MUTED)
    return image.convert("RGB")


def draw_select(draw: ImageDraw.ImageDraw, rect: tuple[int, int, int, int], value: str) -> None:
    draw.rectangle(rect, fill=(0, 8, 7), outline=(154, 236, 185), width=2)
    font = load_font("bahnschrift.ttf", 24)
    draw.text((rect[0] + 14, rect[1] + 10), value, font=font, fill=(252, 243, 189))
    arrow_x = rect[2] - 22
    arrow_y = (rect[1] + rect[3]) // 2
    draw.polygon(((arrow_x - 6, arrow_y - 3), (arrow_x + 6, arrow_y - 3), (arrow_x, arrow_y + 5)), fill=(154, 236, 185))


def draw_slider(draw: ImageDraw.ImageDraw, x: int, y: int, width: int, label: str, value: float) -> None:
    label_font = load_font("bahnschrift.ttf", 20)
    draw.text((x, y - 22), label, font=label_font, fill=MUTED)
    draw.line((x, y, x + width, y), fill=(78, 133, 103), width=4)
    knob_x = x + int(width * value)
    draw.rounded_rectangle((knob_x - 17, y - 13, knob_x + 17, y + 13), radius=10, fill=(137, 194, 153), outline=(194, 230, 189), width=2)


def draw_settings_preview() -> Image.Image:
    image = draw_background()
    draw_header(
        image,
        "Configurable In-Game Menu",
        "Pick texture packs, stack overlay layers, tune scale and position, preview instantly.",
    )
    draw = ImageDraw.Draw(image)
    title_font = load_font("bahnschrift.ttf", 30)
    small_font = load_font("bahnschrift.ttf", 22)

    rounded_panel(image, (90, 386, 1010, 930), fill=(4, 15, 15, 186), outline=PANEL_LINE, width=3)
    draw.text((130, 426), "Texture pack", font=title_font, fill=TEXT)
    draw_select(draw, (130, 478, 610, 512), "default")
    draw.text((650, 485), "34 base icons", font=small_font, fill=MUTED)

    draw.text((130, 586), "Overlay layers", font=title_font, fill=TEXT)
    draw.text((652, 593), "2 active", font=small_font, fill=(255, 232, 166))
    draw.rounded_rectangle((744, 574, 928, 618), radius=3, fill=(129, 143, 130), outline=(198, 80, 112), width=2)
    draw.text((812, 582), "+ ADD", font=load_font("bahnschrift.ttf", 24), fill=(12, 35, 33))

    for index, (pack, mode) in enumerate((("vanilla", "custom"), ("status_icons", "top-left"))):
        y = 646 + index * 122
        draw.rounded_rectangle((120, y, 960, y + 92), radius=8, fill=(3, 12, 13, 174), outline=(104, 183, 157), width=2)
        draw_select(draw, (146, y + 20, 478, y + 52), pack)
        draw_select(draw, (506, y + 20, 838, y + 52), mode)
        draw.rounded_rectangle((858, y + 15, 928, y + 58), radius=3, fill=(130, 141, 130), outline=(198, 80, 112), width=2)
        draw.text((888, y + 21), "X", font=load_font("bahnschrift.ttf", 25), fill=(12, 35, 33))
        draw_slider(draw, 146, y + 78, 218, "scale", 0.54 - index * 0.12)
        draw_slider(draw, 422, y + 78, 218, "x", 0.45 - index * 0.06)
        draw_slider(draw, 698, y + 78, 218, "y", 0.62 - index * 0.18)

    rounded_panel(image, (1070, 386, 1818, 930), fill=(4, 15, 15, 186), outline=PANEL_LINE, width=3)
    draw.text((1110, 426), "Live preview", font=title_font, fill=TEXT)
    draw_select(draw, (1110, 478, 1762, 512), "antidama1")
    rounded_panel(image, (1110, 560, 1762, 820), fill=(5, 18, 18, 190), outline=(80, 149, 142), width=2)
    hero = compose_overlay_icon("antidama1", VANILLA_OVERLAY_DIR, 250, 0.64, (140, 130))
    status = load_rgba(overlay_path(STATUS_OVERLAY_DIR, "antidama1"))
    status_fit = fit_image(status, (88, 88))
    hero.alpha_composite(status_fit, (8, 6))
    image.alpha_composite(fit_image(hero, (260, 260)), (1308, 560))

    preview_items = ("antidama1", "antirad", "antibiotics", "opium", "stabilozine")
    for index, item in enumerate(preview_items):
        icon = compose_overlay_icon(item, STATUS_OVERLAY_DIR, 120, 0.34, (3, 2))
        x = 1138 + index * 128
        y = 846
        image.alpha_composite(icon_canvas(icon, 96, ACCENT_ALT if index % 2 else ACCENT), (x, y))

    for index, label in enumerate(("CANCEL", "RESET", "APPLY")):
        x = 90 + index * 612
        draw.rounded_rectangle((x, 970, x + 510, 1014), radius=3, fill=(137, 149, 135), outline=(198, 80, 112), width=2)
        label_font = load_font("bahnschrift.ttf", 25)
        label_w, _ = text_size(draw, label, label_font)
        draw.text((x + 255 - label_w // 2, 978), label, font=label_font, fill=(11, 33, 32))
    return image.convert("RGB")


def planned_outputs(output_dir: Path) -> tuple[Path, ...]:
    return (
        output_dir / "01_default_texture_pack.png",
        output_dir / "02_status_icon_overlays.png",
        output_dir / "03_vanilla_overlays.png",
        output_dir / "04_configurable_menu.png",
    )


def validate_inputs() -> None:
    missing = []
    for shape in ("ampoule", "vial", "dart_syringe", "insulin_syringe", "pocket_injector"):
        path = TEXTUREPACK_DIR / shape / "base" / "icon.png"
        if not path.exists():
            missing.append(path)
    for item in {card.item for card in (*DEFAULT_ITEMS, *STATUS_ITEMS, *VANILLA_ITEMS)}:
        try:
            paths = (icon_path(item), overlay_path(STATUS_OVERLAY_DIR, item), overlay_path(VANILLA_OVERLAY_DIR, item))
        except FileNotFoundError as error:
            missing.append(Path(str(error)))
            continue
        for path in paths:
            if not path.exists():
                missing.append(path)
    if missing:
        missing_text = "\n".join(f"- {path}" for path in missing)
        raise FileNotFoundError(f"Missing V2 preview source assets:\n{missing_text}")


def main() -> None:
    args = parse_args()
    validate_inputs()
    outputs = planned_outputs(args.output_dir)
    if args.dry_run:
        print("Would write:")
        for path in outputs:
            print(f"- {path}")
        return

    args.output_dir.mkdir(parents=True, exist_ok=True)
    images = (
        draw_texture_pack_preview(),
        draw_overlay_showcase(
            "Status Icon Overlays",
            "Affliction-style badges can sit on top of any texture pack.",
            STATUS_ITEMS,
            STATUS_OVERLAY_DIR,
            "status",
        ),
        draw_overlay_showcase(
            "Vanilla Item Overlays",
            "Keep familiar vanilla symbols while using cleaner custom item art.",
            VANILLA_ITEMS,
            VANILLA_OVERLAY_DIR,
            "vanilla",
        ),
        draw_settings_preview(),
    )
    for image, output in zip(images, outputs, strict=True):
        image.save(output)
        print(f"Wrote {output}")


if __name__ == "__main__":
    main()
