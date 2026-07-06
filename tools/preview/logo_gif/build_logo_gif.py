from __future__ import annotations

from argparse import ArgumentParser
from dataclasses import dataclass
from pathlib import Path
import math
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


SIZE = 268
SCALE = 3
CANVAS_SIZE = SIZE * SCALE
FRAME_COUNT = 72
FRAME_DURATION_MS = 50
FONT_DIR = PROJECT_ROOT / "source" / "fonts"
OUTPUT_PATH = PROJECT_ROOT / "preview" / "logo.gif"


@dataclass(frozen=True)
class IconSource:
    vanilla: Path
    custom: Path
    overlays: tuple[Path, ...]


ICON_SOURCE = IconSource(
    vanilla=PROJECT_ROOT / "source" / "texturepacks" / "vanilla" / "syringe" / "items" / "stabilozine" / "icon.png",
    custom=PROJECT_ROOT / "source" / "texturepacks" / "default" / "ampoule" / "items" / "stabilozine" / "icon.png",
    overlays=(
        PROJECT_ROOT / "source" / "overlaypacks" / "status_icons" / "overlays" / "stabilozineeffect.png",
        PROJECT_ROOT / "source" / "overlaypacks" / "status_icons" / "overlays" / "vigor.png",
        PROJECT_ROOT / "source" / "overlaypacks" / "vanilla" / "overlays" / "stabilozine.png",
    ),
)


def parse_args():
    parser = ArgumentParser(description="Build the animated 268x268 Medical Icons V2 Workshop logo GIF.")
    parser.add_argument(
        "--output",
        type=Path,
        default=OUTPUT_PATH,
        help="Output GIF path. Defaults to preview/logo.gif.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Validate inputs and print the planned output path without writing the GIF.",
    )
    return parser.parse_args()


def load_font(name: str, size: int) -> ImageFont.ImageFont:
    path = FONT_DIR / name
    if path.exists():
        return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def ease(value: float) -> float:
    return 0.5 - math.cos(value * math.pi) * 0.5


def wave(value: float) -> float:
    return math.sin(value * math.tau)


def load_rgba(path: Path) -> Image.Image:
    if not path.exists():
        raise FileNotFoundError(path)
    return Image.open(path).convert("RGBA")


def fit_icon(icon: Image.Image, max_size: int) -> Image.Image:
    return ImageOps.contain(icon, (max_size, max_size), Image.Resampling.LANCZOS)


def draw_text(
    draw: ImageDraw.ImageDraw,
    xy: tuple[int, int],
    text: str,
    font: ImageFont.ImageFont,
    fill: tuple[int, int, int],
    stroke: tuple[int, int, int] = (4, 5, 7),
    stroke_width: int = 2,
) -> None:
    draw.text(xy, text, font=font, fill=fill, stroke_width=stroke_width, stroke_fill=stroke)


def text_size(draw: ImageDraw.ImageDraw, text: str, font: ImageFont.ImageFont, stroke_width: int = 0) -> tuple[int, int]:
    box = draw.textbbox((0, 0), text, font=font, stroke_width=stroke_width)
    return box[2] - box[0], box[3] - box[1]


def gradient_background(frame_index: int) -> Image.Image:
    phase = frame_index / FRAME_COUNT
    image = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (92, 38, 42, 255))
    draw = ImageDraw.Draw(image)

    for y in range(CANVAS_SIZE):
        blend = y / CANVAS_SIZE
        pulse = (wave(phase * 0.45 + blend * 0.4) + 1) * 0.5
        r = int(86 + 48 * (1 - abs(blend - 0.52)) + 8 * pulse)
        g = int(34 + 22 * blend + 4 * pulse)
        b = int(38 + 16 * (1 - blend) + 4 * pulse)
        draw.line((0, y, CANVAS_SIZE, y), fill=(r, g, b, 255))

    ribs = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))
    rib_draw = ImageDraw.Draw(ribs)
    for y in range(0, CANVAS_SIZE, 8 * SCALE):
        rib_draw.line((0, y, CANVAS_SIZE, y), fill=(255, 202, 184, 156), width=SCALE)
        rib_draw.line((0, y + 2 * SCALE, CANVAS_SIZE, y + 2 * SCALE), fill=(49, 11, 18, 86), width=SCALE)
    image.alpha_composite(ribs)

    radar = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (0, 0, 0, 0))
    radar_draw = ImageDraw.Draw(radar)
    center = (CANVAS_SIZE // 2 + 4 * SCALE, 154 * SCALE)
    for radius in range(36 * SCALE, 184 * SCALE, 37 * SCALE):
        alpha = max(38, 104 - radius // (3 * SCALE))
        radar_draw.ellipse(
            (center[0] - radius, center[1] - radius, center[0] + radius, center[1] + radius),
            outline=(255, 173, 150, alpha + 28),
            width=2 * SCALE,
        )
    for angle in range(0, 360, 30):
        radians = math.radians(angle + phase * 24)
        radar_draw.line(
            (
                center[0],
                center[1],
                center[0] + math.cos(radians) * 190 * SCALE,
                center[1] + math.sin(radians) * 190 * SCALE,
            ),
            fill=(255, 173, 150, 48),
            width=SCALE,
        )
    image.alpha_composite(radar)

    vignette = Image.new("L", (CANVAS_SIZE, CANVAS_SIZE), 0)
    vignette_draw = ImageDraw.Draw(vignette)
    vignette_draw.ellipse(
        (-68 * SCALE, -56 * SCALE, 336 * SCALE, 340 * SCALE),
        fill=226,
    )
    shade = Image.new("RGBA", (CANVAS_SIZE, CANVAS_SIZE), (45, 12, 18, 46))
    image = Image.composite(image, shade, ImageOps.invert(vignette))
    return image


def draw_heartbeat(image: Image.Image, frame_index: int) -> None:
    phase = frame_index / FRAME_COUNT
    draw = ImageDraw.Draw(image)
    base_y = 101 * SCALE
    points = []
    for x in range(-20 * SCALE, 288 * SCALE, 2 * SCALE):
        local = ((x / SCALE) / 88 + phase * 1.8) % 1
        y = base_y + math.sin(local * math.tau) * 2.2 * SCALE
        if 0.23 < local < 0.29:
            y -= (1 - abs(local - 0.26) / 0.03) * 30 * SCALE
        elif 0.29 <= local < 0.36:
            y += (1 - abs(local - 0.325) / 0.035) * 21 * SCALE
        elif 0.58 < local < 0.70:
            y -= math.sin((local - 0.58) / 0.12 * math.pi) * 8 * SCALE
        points.append((x, int(y)))

    glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    glow_draw = ImageDraw.Draw(glow)
    glow_draw.line(points, fill=(146, 255, 118, 110), width=5 * SCALE, joint="curve")
    glow = glow.filter(ImageFilter.GaussianBlur(3 * SCALE))
    image.alpha_composite(glow)
    draw.line(points, fill=(192, 255, 125, 225), width=2 * SCALE, joint="curve")

    scan_x = int(((phase * 1.3) % 1) * CANVAS_SIZE)
    draw.line((scan_x, 82 * SCALE, scan_x, 122 * SCALE), fill=(255, 211, 83, 145), width=SCALE)


def make_icon_plate(vanilla: Image.Image, custom: Image.Image, frame_index: int) -> Image.Image:
    phase = frame_index / FRAME_COUNT
    local = (phase * 2.0) % 1
    blend = ease(local * 2) if local < 0.5 else ease((1 - local) * 2)
    jitter = int(wave(phase * 4) * 2 * SCALE)
    plate_size = 113 * SCALE
    plate = Image.new("RGBA", (plate_size, plate_size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(plate)

    margin = 7 * SCALE
    draw.rounded_rectangle(
        (margin, margin, plate_size - margin, plate_size - margin),
        radius=15 * SCALE,
        fill=(10, 8, 10, 185),
        outline=(255, 211, 83, 190),
        width=2 * SCALE,
    )
    draw.rounded_rectangle(
        (15 * SCALE, 15 * SCALE, plate_size - 15 * SCALE, plate_size - 15 * SCALE),
        radius=11 * SCALE,
        outline=(164, 255, 112, 88),
        width=SCALE,
    )

    max_size = 82 * SCALE
    vanilla_fit = fit_icon(vanilla, max_size)
    custom_fit = fit_icon(custom, max_size)
    icon_layer = Image.new("RGBA", (max_size, max_size), (0, 0, 0, 0))
    vx = (max_size - vanilla_fit.width) // 2
    vy = (max_size - vanilla_fit.height) // 2
    cx = (max_size - custom_fit.width) // 2
    cy = (max_size - custom_fit.height) // 2
    vanilla_alpha = vanilla_fit.copy()
    vanilla_alpha.putalpha(vanilla_alpha.getchannel("A").point(lambda value: int(value * (1 - blend))))
    custom_alpha = custom_fit.copy()
    custom_alpha.putalpha(custom_alpha.getchannel("A").point(lambda value: int(value * blend)))
    icon_layer.alpha_composite(vanilla_alpha, (vx - jitter, vy))
    icon_layer.alpha_composite(custom_alpha, (cx + jitter, cy))

    shadow = Image.new("RGBA", icon_layer.size, (0, 0, 0, 0))
    shadow.putalpha(icon_layer.getchannel("A").filter(ImageFilter.GaussianBlur(4 * SCALE)))
    plate.alpha_composite(shadow, ((plate_size - max_size) // 2 + 3 * SCALE, (plate_size - max_size) // 2 + 4 * SCALE))
    plate.alpha_composite(icon_layer, ((plate_size - max_size) // 2, (plate_size - max_size) // 2))

    label_font = load_font("bahnschrift.ttf", 8 * SCALE)
    label = "CUSTOM" if blend > 0.55 else "VANILLA"
    label_fill = (255, 211, 83) if blend > 0.55 else (222, 226, 215)
    label_w, _ = text_size(draw, label, label_font)
    draw.rounded_rectangle(
        (29 * SCALE, 86 * SCALE, 84 * SCALE, 100 * SCALE),
        radius=5 * SCALE,
        fill=(0, 0, 0, 165),
        outline=(label_fill[0], label_fill[1], label_fill[2], 120),
        width=SCALE,
    )
    draw.text(((plate_size - label_w) // 2, 88 * SCALE), label, font=label_font, fill=label_fill)
    return plate


def draw_overlay_badges(image: Image.Image, overlays: tuple[Image.Image, ...], frame_index: int) -> None:
    phase = frame_index / FRAME_COUNT
    center = (188 * SCALE, 168 * SCALE)
    badge_size = 28 * SCALE
    for index, overlay in enumerate(overlays):
        offset_phase = phase + index / len(overlays)
        angle = offset_phase * math.tau
        radius_x = (47 + 5 * wave(phase + index * 0.17)) * SCALE
        radius_y = (30 + 4 * wave(phase * 0.7 + index * 0.23)) * SCALE
        x = int(center[0] + math.cos(angle) * radius_x - badge_size / 2)
        y = int(center[1] + math.sin(angle) * radius_y - badge_size / 2)
        fitted = fit_icon(overlay, int(badge_size * 0.74))

        badge = Image.new("RGBA", (badge_size, badge_size), (0, 0, 0, 0))
        draw = ImageDraw.Draw(badge)
        accent = (166, 255, 111) if index % 2 == 0 else (255, 91, 122)
        draw.ellipse((2 * SCALE, 2 * SCALE, badge_size - 2 * SCALE, badge_size - 2 * SCALE), fill=(11, 10, 12, 210))
        draw.ellipse(
            (2 * SCALE, 2 * SCALE, badge_size - 2 * SCALE, badge_size - 2 * SCALE),
            outline=(*accent, 215),
            width=2 * SCALE,
        )
        badge.alpha_composite(fitted, ((badge_size - fitted.width) // 2, (badge_size - fitted.height) // 2))
        image.alpha_composite(badge, (x, y))

    draw = ImageDraw.Draw(image)
    for step in range(3):
        alpha = 80 - step * 18
        inset = (step * 8 + 28) * SCALE
        draw.arc(
            (
                center[0] - inset,
                center[1] - int(inset * 0.64),
                center[0] + inset,
                center[1] + int(inset * 0.64),
            ),
            int(phase * 360 + step * 38),
            int(phase * 360 + step * 38 + 112),
            fill=(166, 255, 111, alpha),
            width=SCALE,
        )


def draw_title(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    title_font = load_font("Bangers-Regular.ttf", 29 * SCALE)
    v2_font = load_font("Bangers-Regular.ttf", 61 * SCALE)
    small_font = load_font("bahnschrift.ttf", 8 * SCALE)

    draw_text(draw, (38 * SCALE, 8 * SCALE), "MEDICAL", title_font, (250, 248, 226), stroke_width=2 * SCALE)
    draw_text(draw, (43 * SCALE, 38 * SCALE), "ICONS", title_font, (250, 248, 226), stroke_width=2 * SCALE)
    draw_text(draw, (145 * SCALE, 7 * SCALE), "V2", v2_font, (255, 211, 83), stroke=(47, 17, 16), stroke_width=3 * SCALE)
    draw.line((12 * SCALE, 72 * SCALE, 255 * SCALE, 72 * SCALE), fill=(255, 91, 122, 180), width=2 * SCALE)

    draw.rounded_rectangle(
        (21 * SCALE, 232 * SCALE, 247 * SCALE, 253 * SCALE),
        radius=7 * SCALE,
        fill=(8, 8, 10, 178),
        outline=(166, 255, 111, 145),
        width=SCALE,
    )
    caption = "CONFIGURABLE TEXTURES + OVERLAYS"
    caption_w, caption_h = text_size(draw, caption, small_font)
    draw.text(
        ((CANVAS_SIZE - caption_w) // 2, 238 * SCALE),
        caption,
        font=small_font,
        fill=(236, 245, 218),
    )


def draw_config_sliders(image: Image.Image, frame_index: int) -> None:
    phase = frame_index / FRAME_COUNT
    draw = ImageDraw.Draw(image)
    x = 18 * SCALE
    y = 142 * SCALE
    width = 83 * SCALE
    label_font = load_font("bahnschrift.ttf", 7 * SCALE)
    labels = ("SCALE", "POSITION X", "POSITION Y")
    colors = ((255, 211, 83), (166, 255, 111), (255, 91, 122))
    for index, label in enumerate(labels):
        row_y = y + index * 26 * SCALE
        draw.text((x, row_y - 10 * SCALE), label, font=label_font, fill=(228, 232, 218))
        draw.rounded_rectangle(
            (x, row_y, x + width, row_y + 8 * SCALE),
            radius=4 * SCALE,
            fill=(4, 5, 6, 170),
            outline=(*colors[index], 125),
            width=SCALE,
        )
        knob_x = x + int((0.18 + 0.68 * ease((phase * 1.4 + index * 0.21) % 1)) * width)
        draw.ellipse(
            (knob_x - 5 * SCALE, row_y - 4 * SCALE, knob_x + 5 * SCALE, row_y + 12 * SCALE),
            fill=colors[index],
            outline=(3, 4, 4, 230),
            width=SCALE,
        )


def build_frame(vanilla: Image.Image, custom: Image.Image, overlays: tuple[Image.Image, ...], frame_index: int) -> Image.Image:
    image = gradient_background(frame_index)
    draw_heartbeat(image, frame_index)
    draw_title(image)
    draw_config_sliders(image, frame_index)

    plate = make_icon_plate(vanilla, custom, frame_index)
    image.alpha_composite(plate, (132 * SCALE, 111 * SCALE))
    draw_overlay_badges(image, overlays, frame_index)

    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS).convert("P", palette=Image.Palette.ADAPTIVE, colors=128)


def validate_inputs() -> None:
    missing = [path for path in [ICON_SOURCE.vanilla, ICON_SOURCE.custom, *ICON_SOURCE.overlays] if not path.exists()]
    if missing:
        missing_text = "\n".join(f"- {path}" for path in missing)
        raise FileNotFoundError(f"Missing logo GIF source images:\n{missing_text}")


def main() -> None:
    args = parse_args()
    validate_inputs()
    if args.dry_run:
        print(f"Would write {args.output}")
        return

    vanilla = load_rgba(ICON_SOURCE.vanilla)
    custom = load_rgba(ICON_SOURCE.custom)
    overlays = tuple(load_rgba(path) for path in ICON_SOURCE.overlays)
    frames = [build_frame(vanilla, custom, overlays, index) for index in range(FRAME_COUNT)]
    args.output.parent.mkdir(parents=True, exist_ok=True)
    frames[0].save(
        args.output,
        save_all=True,
        append_images=frames[1:],
        duration=FRAME_DURATION_MS,
        loop=0,
        optimize=True,
        disposal=2,
    )
    print(f"Wrote {args.output}")


if __name__ == "__main__":
    main()
