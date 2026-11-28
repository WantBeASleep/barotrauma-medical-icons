"""Сравнение нативного RGBA PNG с эталоном без сторонних библиотек."""

import json
from pathlib import Path
import struct
import sys
import zlib

from dev_client import RussianParser, UserError, project_root


def rgba(path: Path) -> tuple[int, int, list[list[int]]]:
    """Читает 8-битный RGBA PNG без interlace, включая все пять фильтров."""
    data = path.read_bytes()
    if data[:8] != b"\x89PNG\r\n\x1a\n":
        raise UserError("Ожидался PNG.")
    offset, compressed = 8, bytearray()
    width = height = 0
    while offset < len(data):
        length = struct.unpack_from(">I", data, offset)[0]
        kind = data[offset + 4:offset + 8]
        payload = data[offset + 8:offset + 8 + length]
        if kind == b"IHDR":
            width, height, depth, color, _, _, interlace = struct.unpack(">IIBBBBB", payload)
            if (depth, color, interlace) != (8, 6, 0):
                raise UserError("Проверка рассчитана на RGBA8 PNG без interlace.")
        if kind == b"IDAT":
            compressed.extend(payload)
        offset += length + 12
    raw = zlib.decompress(compressed)
    stride = width * 4
    if len(raw) != height * (stride + 1):
        raise UserError("Неверный размер распакованных строк PNG.")
    previous = bytearray(stride)
    result = bytearray()
    for y in range(height):
        start = y * (stride + 1)
        filter_type = raw[start]
        row = bytearray(raw[start + 1:start + 1 + stride])
        for x in range(stride):
            left = row[x - 4] if x >= 4 else 0
            up = previous[x]
            upper_left = previous[x - 4] if x >= 4 else 0
            if filter_type == 0:
                predictor = 0
            elif filter_type == 1:
                predictor = left
            elif filter_type == 2:
                predictor = up
            elif filter_type == 3:
                predictor = (left + up) // 2
            elif filter_type == 4:
                estimate = left + up - upper_left
                distances = [abs(estimate - p) for p in (left, up, upper_left)]
                predictor = (left, up, upper_left)[distances.index(min(distances))]
            else:
                raise UserError("Неизвестный фильтр PNG.")
            row[x] = (row[x] + predictor) & 255
        result.extend(row)
        previous = row
    return width, height, [list(result[index:index + 4]) for index in range(0, len(result), 4)]


def main() -> int:
    parser = RussianParser(description=__doc__, add_help=False)
    parser.add_argument("-h", "--help", action="help", help="показать справку и завершить")
    parser.add_argument("result", type=Path, help="image-backend.json, созданный нативной probe")
    parser.add_argument("--expected", type=Path, help="pixels.json с expected; по умолчанию CSharp/Client/Images/fixtures/pixels.json проекта")
    args = parser.parse_args()
    try:
        result = json.loads(args.result.read_text(encoding="utf-8"))
        expected_path = args.expected or project_root() / "CSharp/Client/Images/fixtures/pixels.json"
        expected = json.loads(expected_path.read_text(encoding="utf-8"))["expected"]
        width, height, pixels = rgba(Path(result["path"]))
        if pixels != expected:
            raise UserError(f"RGBA не совпали: фактически {pixels}, ожидалось {expected}")
        print(f"Нативный Compose: {len(pixels)}/{len(expected)} RGBA совпали ({width}×{height}); alpha, clip, nearest проверены.")
    except (UserError, OSError, ValueError) as error:
        print(f"Ошибка: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
