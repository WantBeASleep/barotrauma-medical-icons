"""Изолированный клиент Barotrauma для проверки DEV-мода без ввода ОС."""

from __future__ import annotations

import argparse
import contextlib
import hashlib
import io
import json
import math
import os
from pathlib import Path
import shutil
import stat
import subprocess
import sys
import time
import uuid
import xml.etree.ElementTree as ET


HERE = Path(__file__).resolve().parent
MARKER = ".medical-icons-dev-runtime.json"
IDENTITY = "medical-icons-dev21"


class UserError(Exception):
    """Ожидаемая ошибка пользователя или среды."""


class RussianParser(argparse.ArgumentParser):
    """Локализует стандартные подписи через публичные методы argparse."""

    def format_help(self) -> str:
        return super().format_help().replace("usage:", "использование:", 1).replace("positional arguments:", "аргументы:").replace("options:", "параметры:")

    def format_usage(self) -> str:
        return super().format_usage().replace("usage:", "использование:", 1)

    def error(self, message: str) -> None:
        self.print_usage(sys.stderr)
        self.exit(2, f"Ошибка аргументов: {message}\n")


def project_root() -> Path:
    for candidate in HERE.parents:
        if (candidate / "filelist.xml").is_file():
            return candidate
    raise UserError("Не найден корень проекта с filelist.xml.")


def game_root() -> Path:
    for candidate in HERE.parents:
        if (candidate / "Barotrauma.exe").is_file():
            return candidate
    raise UserError("Не найден каталог игры; передайте --game-root.")


def sha(path: Path, algorithm: str = "sha256") -> str:
    result = hashlib.new(algorithm)
    with path.open("rb") as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b""):
            result.update(block)
    return result.hexdigest().upper()


def powershell(script: str, *arguments: str) -> None:
    subprocess.run(["pwsh", "-NoProfile", "-File", str(HERE / script), *map(str, arguments)], check=True)


def paths(args: argparse.Namespace) -> tuple[Path, Path, Path]:
    game = (args.game_root or game_root()).resolve()
    runtime = (args.runtime or game / "Temp" / IDENTITY).resolve()
    project = (args.project or project_root()).resolve()
    expected = game / "Temp" / IDENTITY
    if expected.exists() and getattr(expected.lstat(), "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT:
        raise UserError("Корень собственного runtime не должен быть junction или symlink.")
    if runtime != expected.resolve():
        raise UserError(f"Разрешён только собственный runtime: {expected}")
    if not (game / "Barotrauma.exe").is_file() or not (project / "filelist.xml").is_file():
        raise UserError("Проверьте каталог игры и проекта.")
    return game, runtime, project


def require_runtime(runtime: Path) -> None:
    marker = runtime / MARKER
    try:
        identity = json.loads(marker.read_text(encoding="utf-8")).get("identity") if marker.is_file() else None
    except (ValueError, AttributeError) as error:
        raise UserError("Повреждён маркер собственной среды.") from error
    if identity != IDENTITY:
        raise UserError("Каталог не принадлежит этому стенду: отсутствует корректный маркер.")


def active_process(runtime: Path) -> bool:
    record = runtime / "dev-process.json"
    if not record.is_file():
        return False
    try:
        data = json.loads(record.read_text(encoding="utf-8-sig"))
        process_id = int(data["pid"])
        if process_id <= 0 or not isinstance(data["started"], str):
            raise ValueError("Некорректная запись процесса")
    except (ValueError, TypeError, KeyError) as error:
        raise UserError("Повреждена запись собственного процесса; PID не использован.") from error
    # PID может быть переиспользован: проверяем путь и время создания, чужие процессы не трогаем.
    script = "$p=Get-Process -Id " + str(process_id) + " -ErrorAction SilentlyContinue; if($p){[ordered]@{path=$p.Path;started=$p.StartTime.ToUniversalTime().ToString('O')}|ConvertTo-Json -Compress}; exit 0"
    result = subprocess.run(["pwsh", "-NoProfile", "-Command", script], capture_output=True, text=True, check=True)
    if not result.stdout.strip():
        return False
    actual = json.loads(result.stdout)
    if Path(actual["path"]).resolve() != (runtime / "Barotrauma.exe").resolve() or actual["started"] != data["started"]:
        raise UserError("Сохранённый PID теперь принадлежит другому процессу; действие отменено.")
    return True


def reset_save_path(root: ET.Element) -> None:
    """Убирает варианты регистра атрибута игры перед изоляцией профиля."""
    for key in list(root.attrib):
        if key.casefold() == "savepath":
            del root.attrib[key]
    root.set("savepath", "")


def configure_luacs(runtime: Path) -> None:
    """Нормализует defaults и сохранённые overrides только изолированной копии."""
    values = {"CsRunPolicy": "Enabled", "DisableLuaSandbox": "False", "IsCsEnabledForSession": "True"}
    defaults = runtime / "LocalMods/2559634234/Config/SettingsShared.xml"
    xml = ET.parse(defaults)
    for setting in xml.findall("./Settings/Setting"):
        if setting.get("Name") in values:
            setting.set("Value", values[setting.get("Name")])
    xml.write(defaults, encoding="utf-8", xml_declaration=True)
    persisted = runtime / "Data/Mods/LuaCsForBarotrauma/SettingsData.xml"
    xml = ET.parse(persisted) if persisted.is_file() else ET.ElementTree(ET.Element("Configuration"))
    group = xml.getroot().find("LuaCsForBarotrauma")
    if group is None:
        group = ET.SubElement(xml.getroot(), "LuaCsForBarotrauma")
    for name, value in values.items():
        setting = group.find(name)
        if setting is None:
            setting = ET.SubElement(group, name)
        setting.set("Value", value)
    persisted.parent.mkdir(parents=True, exist_ok=True)
    xml.write(persisted, encoding="utf-8", xml_declaration=True)


def setup(args: argparse.Namespace, game: Path, runtime: Path, project: Path) -> None:
    if not (320 <= args.width <= 16384 and 200 <= args.height <= 16384):
        raise UserError("Размер окна должен быть в пределах 320..16384 × 200..16384.")
    if runtime.exists():
        require_runtime(runtime)
        if not args.overwrite:
            raise UserError("Среда уже существует. Для пересоздания файлов используйте setup --overwrite; профиль сохраняется.")
        if active_process(runtime):
            raise UserError("Перед setup остановите собственный dev-процесс.")
    workshop = (args.luacs or game.parents[1] / "workshop/content/602960/2559634234").resolve()
    if not (workshop / "Content/Publicized/Windows/Barotrauma.dll").is_file():
        raise UserError("Не найдены текущие LuaCs refs в Content/Publicized/Windows; укажите --luacs.")
    print(f"Копирование игры {game} → {runtime}; LuaCs: {workshop}")
    print("Профиль, SaveFolder, trust и бинарники будут только внутри runtime.")
    if args.dry_run:
        return
    runtime.mkdir(parents=True, exist_ok=True)
    (runtime / MARKER).write_text(json.dumps({"identity": IDENTITY, "game": str(game), "project": str(project)}, ensure_ascii=False), encoding="utf-8")
    for source in game.iterdir():
        if source.is_file() and source.suffix.lower() in {".exe", ".dll", ".json", ".xml", ".txt"} and source.name not in {"config_player.xml", "serversettings.xml", "crashreport.log", ".last_crash.xml"}:
            shutil.copy2(source, runtime / source.name)
    for name in ("Data", "Submarines", "x64"):
        shutil.copytree(game / name, runtime / name, dirs_exist_ok=True, ignore=shutil.ignore_patterns("approvedassemblies.xml"))
    for name in ("Content", "DLC"):
        target = runtime / name
        if not target.exists():
            powershell("junction.ps1", "-Source", game / name, "-Destination", target)
    for name in ("Saves", "Profile", "LocalMods", "DevTools", "DevIpc", "DevProbes"):
        (runtime / name).mkdir(exist_ok=True)
    shutil.copytree(workshop, runtime / "LocalMods/2559634234", dirs_exist_ok=True)
    configure_luacs(runtime)
    # Реестр только этой копии; ключи совпадают с PluginAssemblyInfo: полный путь + MD5 байтов.
    approvals = ET.Element("ApprovedAssemblies")
    for side in ("Client", "Server"):
        dll = runtime / f"LocalMods/2559634234/Windows/{side}/LuaCsForBarotraumaPlugin{side}.dll"
        ET.SubElement(approvals, "ApprovedAssembly", filePath=dll.as_posix(), hash=sha(dll, "md5"))
    ET.ElementTree(approvals).write(runtime / "Data/approvedassemblies.xml", encoding="utf-8", xml_declaration=True)
    config = ET.parse(game / "config_player.xml")
    root = config.getroot()
    # LuaCsFile разрешает запись в DefaultSaveFolder; пустой SavePath сохраняет этот контракт.
    reset_save_path(root)
    for key, value in {"savedebugconsolelogs": "true", "verboselogging": "true", "enablesplashscreen": "false", "enablesubmarineautosave": "false", "pauseonfocuslost": "false", "language": args.language}.items():
        root.set(key, value)
    graphics = root.find("graphicssettings")
    for key, value in {"displaymode": "Windowed", "width": str(args.width), "height": str(args.height), "vsync": "false", "framelimit": "60"}.items():
        graphics.set(key, value)
    packages = root.find("./contentpackages/regularpackages")
    if packages is None:
        group = root.find("contentpackages")
        if group is None:
            group = ET.SubElement(root, "contentpackages")
            ET.SubElement(group, "corepackage", path="Content/ContentPackages/Vanilla.xml")
        packages = ET.SubElement(group, "regularpackages")
    packages.clear()
    for name in ("2559634234", "medical-icons"):
        ET.SubElement(packages, "package", path=f"LocalMods/{name}/filelist.xml")
    config.write(runtime / "config_player.xml", encoding="utf-8", xml_declaration=True)
    powershell("patch_copy.ps1", "-GameRoot", game, "-Runtime", runtime)
    sync(args, game, runtime, project)
    print("Изолированная среда готова; выполните build, затем start.")


def sync(args: argparse.Namespace, game: Path, runtime: Path, project: Path) -> None:
    require_runtime(runtime)
    target = runtime / "LocalMods/medical-icons"
    names = [name for name in ("Lua", "CSharp", "assets", "filelist.xml", "ModConfig.xml", "RunConfig.xml") if (project / name).exists()]
    captured_autorun = None
    if getattr(args, "capture_app", False):
        content = (project / "Lua/Autorun/medical_icons_ui.lua").read_text(encoding="utf-8")
        if content.count("app:start()") != 1 or "local app = runtime.new(" not in content:
            raise UserError("Изменился контракт test-only autorun wrapper; синхронизация отменена.")
        captured_autorun = content.replace("app:start()", "MEDICAL_ICONS_DEV_APP = app\napp:start()")
    for name in names:
        if not (target / name).resolve().is_relative_to(runtime.resolve()):
            raise UserError(f"Путь синхронизации выходит за среду: {target / name}")
    print(f"Синхронизация {', '.join(names)}: {project} → {target}")
    if getattr(args, "capture_app", False):
        print("Только в копии autorun: захват app в MEDICAL_ICONS_DEV_APP для проверок контроллера.")
    if args.dry_run:
        return
    target.mkdir(exist_ok=True)
    for name in names:
        source = project / name
        destination = target / name
        if source.is_dir():
            if destination.exists():
                shutil.rmtree(destination)
            shutil.copytree(source, destination)
        else:
            shutil.copy2(source, destination)
    probes = target / "Lua/dev_probes"
    probes.mkdir(exist_ok=True)
    for source in (HERE / "probes").glob("*.lua"):
        shutil.copy2(source, probes / source.name)
    if captured_autorun is not None:
        autorun = target / "Lua/Autorun/medical_icons_ui.lua"
        autorun.write_text(captured_autorun, encoding="utf-8")


def build(args: argparse.Namespace, game: Path, runtime: Path, project: Path) -> None:
    require_runtime(runtime)
    if active_process(runtime):
        raise UserError("Перед заменой startup hook остановите dev-процесс.")
    output = runtime / "DevTools/MedicalIconsDevHook.dll"
    print(f"Сборка тестового startup hook net8 → {output}")
    if args.dry_run:
        return
    powershell("build.ps1", "-GameRoot", game, "-Output", output)


def request(runtime: Path, command: str, value: str, timeout: float, dry_run: bool) -> dict:
    if not math.isfinite(timeout) or timeout <= 0:
        raise UserError("Время ожидания должно быть конечным положительным числом.")
    require_runtime(runtime)
    if not active_process(runtime):
        raise UserError("Собственный dev-процесс не запущен.")
    if command == "probe":
        if Path(value).name != value or not value or value in {".", ".."}:
            raise UserError("Укажите имя probe без каталога, например isolation.")
        source = HERE / "probes" / (value.removesuffix(".lua") + ".lua")
        if not source.is_file():
            raise UserError(f"Probe не найден: {source}")
        filename = source.stem + "." + sha(source)[:16] + ".lua"
        destination = runtime / "LocalMods/medical-icons/Lua/dev_probes" / filename
        if not dry_run:
            destination.parent.mkdir(exist_ok=True)
            shutil.copy2(source, destination)
        # LuaCs кэширует тексты dofile: имя с hash исключает старое содержимое после sync.
        command = "lua"
        runtime_string = json.dumps(runtime.as_posix(), ensure_ascii=False)
        value = 'MEDICAL_ICONS_DEV_RUNTIME=' + runtime_string + '; dofile("LocalMods/medical-icons/Lua/dev_probes/' + filename + '")'
    if command in {"console", "lua"} and ("\n" in value or "\r" in value):
        raise UserError("Команда должна занимать одну физическую строку; используйте dofile для Lua-файла.")
    identity = uuid.uuid4().hex
    payload = {"id": identity, "command": command, "value": value}
    if dry_run:
        print(json.dumps(payload, ensure_ascii=False))
        return {}
    ipc = runtime / "DevIpc"
    temporary = ipc / f"{identity}.request.tmp"
    temporary.write_text(json.dumps(payload, ensure_ascii=False), encoding="utf-8")
    temporary.replace(ipc / f"{identity}.request.json")
    response = ipc / f"{identity}.response.json"
    deadline = time.monotonic() + timeout
    while not response.exists():
        if time.monotonic() > deadline:
            raise UserError(f"Ответ не получен за {timeout:g} с. ID {identity}; запрос сохранён для диагностики.")
        time.sleep(0.1)
    result = json.loads(response.read_text(encoding="utf-8"))
    if result.get("id") != identity:
        raise UserError("ID ответа не совпадает с отправленным запросом.")
    if not result["ok"]:
        raise UserError(str(result["result"]))
    print(json.dumps(result, ensure_ascii=False, indent=2))
    return result


def start(args: argparse.Namespace, game: Path, runtime: Path, project: Path) -> None:
    if args.wait and (not math.isfinite(args.timeout) or args.timeout <= 0):
        raise UserError("Время ожидания должно быть конечным положительным числом.")
    require_runtime(runtime)
    if active_process(runtime):
        raise UserError("Собственный dev-процесс уже запущен.")
    evidence_path = runtime / "save-isolation.json"
    try:
        evidence = json.loads(evidence_path.read_text(encoding="utf-8-sig"))
        profile = Path(evidence["profile"]).resolve()
        valid_patch = (
            evidence["count"] == 1
            and profile == (runtime / "Profile").resolve()
            and profile.is_relative_to(runtime.resolve())
            and evidence["patchedSha256"] == sha(runtime / "Barotrauma.dll")
        )
    except (OSError, ValueError, TypeError, KeyError) as error:
        raise UserError("Нет корректного подтверждения патча изоляции; повторите setup --overwrite.") from error
    if not valid_patch:
        raise UserError("Хеш runtime DLL или профиль не совпал с подтверждённым патчем; запуск отменён.")
    if not (runtime / "DevTools/MedicalIconsDevHook.dll").is_file():
        raise UserError("Сначала выполните build.")
    config_path = runtime / "config_player.xml"
    config = ET.parse(config_path)
    save_values = [value for key, value in config.getroot().attrib.items() if key.casefold() == "savepath"]
    if len(save_values) > 1:
        raise UserError("Неоднозначные атрибуты SavePath в конфиге; повторите setup --overwrite.")
    configured_save = save_values[0] if save_values else ""
    if configured_save:
        path = Path(configured_save)
        resolved_save = (path if path.is_absolute() else runtime / path).resolve()
        if not resolved_save.is_relative_to(runtime.resolve()):
            raise UserError("Настроенный SavePath выходит за собственный runtime; запуск отменён.")
    packages = config.getroot().find("./contentpackages/regularpackages")
    expected_packages = ["LocalMods/2559634234/filelist.xml", "LocalMods/medical-icons/filelist.xml"]
    reset_packages = packages is None or [node.get("path") for node in packages] != expected_packages
    if reset_packages:
        print("Восстановление минимального списка пакетов стенда: LuaCs + Medical Icons.")
    print(f"Фоновый запуск {runtime / 'Barotrauma.exe'}; DOTNET_STARTUP_HOOKS только в окружении дочернего процесса.")
    previous_crashes = [path for path in (runtime / "crashreport.log", runtime / ".last_crash.xml") if path.exists()]
    if previous_crashes:
        print("Предыдущий отчёт собственного процесса будет сохранён в DevIpc до запуска.")
    if not args.dry_run:
        if reset_packages:
            if packages is None:
                group = config.getroot().find("contentpackages")
                if group is None:
                    group = ET.SubElement(config.getroot(), "contentpackages")
                    ET.SubElement(group, "corepackage", path="Content/ContentPackages/Vanilla.xml")
                packages = ET.SubElement(group, "regularpackages")
            packages.clear()
            for path in expected_packages:
                ET.SubElement(packages, "package", path=path)
            config.write(config_path, encoding="utf-8", xml_declaration=True)
        for previous_crash in previous_crashes:
            previous_crash.replace(runtime / "DevIpc" / ("previous-crash-" + str(time.time_ns()) + previous_crash.suffix))
        for pending in (runtime / "DevIpc").glob("*.request.json"):
            pending.replace(pending.with_suffix(".abandoned"))
        # Предыдущий сбой нашего процесса иначе открывает модальное окно до загрузки плагинов.
        for report in runtime.glob("crashreport*.log"):
            report.replace(runtime / "DevIpc" / (str(time.time_ns()) + "-" + report.name))
        powershell("start.ps1", "-Runtime", runtime)
        if args.wait:
            deadline = time.monotonic() + args.timeout
            while time.monotonic() < deadline:
                with contextlib.redirect_stdout(io.StringIO()):
                    result = request(runtime, "status", "", min(10, args.timeout), False)
                state = result["result"]
                if state.get("screen") and not state.get("loading") and state.get("luaCsState"):
                    print(json.dumps(result, ensure_ascii=False, indent=2))
                    break
                time.sleep(0.5)
            else:
                raise UserError("Клиент не завершил загрузку за отведённое время; проверьте dev-hook.log.")


def parser() -> argparse.ArgumentParser:
    result = RussianParser(description=__doc__, add_help=False, usage="%(prog)s [параметры] {setup,build,start,sync,request,stop} ...", epilog="Пример: python tools/dev_client/dev_client.py setup --dry-run")
    result.add_argument("-h", "--help", action="help", help="показать эту справку и завершить")
    result.add_argument("--game-root", type=Path, help="каталог Barotrauma (по умолчанию определяется по расположению проекта)")
    result.add_argument("--runtime", type=Path, help="собственная среда, допускается только <игра>/Temp/medical-icons-dev21")
    result.add_argument("--project", type=Path, help="исходники мода; по умолчанию корень текущего проекта")
    commands = result.add_subparsers(dest="action", required=True, title="команды", metavar="команда")
    descriptions = {"setup": "скопировать игру и LuaCs, изолировать сохранения и доверие", "build": "собрать тестовый startup hook по установленным net8 refs", "start": "запустить собственный клиент в фоне без ввода ОС", "sync": "перезаписать копию DEV-мода и probes актуальными исходниками", "request": "отправить запрос игровому потоку и дождаться ответа", "stop": "завершить только свой клиент через штатный Game.Exit"}
    for name, description in descriptions.items():
        command = commands.add_parser(name, help=description, description=description, add_help=False)
        command.add_argument("-h", "--help", action="help", help="показать справку команды и завершить")
        command.add_argument("--dry-run", action="store_true", help="проверить условия и показать план без записи и запуска")
        if name in {"setup", "sync"}:
            command.add_argument("--capture-app", action="store_true", help="только в копии autorun открыть app для test-only probes, исходник не менять")
        if name == "start":
            command.add_argument("--wait", action="store_true", help="дождаться меню с готовым LuaCs перед следующей командой")
            command.add_argument("--timeout", type=float, default=60, help="предел ожидания --wait, секунды (по умолчанию 60)")
        if name == "setup":
            command.add_argument("--overwrite", action="store_true", help="разрешить перезапись файлов существующей собственной среды; Saves/Profile сохраняются")
            command.add_argument("--luacs", type=Path, help="исходный workshop LuaCs 2559634234; по умолчанию steamapps/workshop/content/602960/2559634234")
            command.add_argument("--language", choices=["Russian", "English"], default="Russian", help="язык нового конфига (по умолчанию Russian)")
            command.add_argument("--width", type=int, default=1280, help="ширина окна (по умолчанию 1280)")
            command.add_argument("--height", type=int, default=720, help="высота окна (по умолчанию 720)")
        if name == "request":
            command.add_argument("command", choices=["status", "console", "lua", "probe", "screenshot", "preview-fixture", "exit"], help="status: состояние/пути; console: штатная команда; lua: cl_lua с экранированием; probe: тестовый Lua-файл; screenshot: GPU PNG; preview-fixture: GPU NN+alpha; exit: выход")
            command.add_argument("value", nargs="?", default="", help="текст команды console/lua, одна физическая строка (по умолчанию пусто)")
        if name in {"request", "stop"}:
            command.add_argument("--timeout", type=float, default=30, help="время ожидания ответа, секунды (по умолчанию 30)")
        if name == "stop":
            command.add_argument("--terminate", action="store_true", help="аварийно завершить собственный PID после проверки пути и времени запуска")
    return result


def main(argv: list[str] | None = None) -> int:
    args = parser().parse_args(argv)
    try:
        game, runtime, project = paths(args)
        if args.action == "request":
            request(runtime, args.command, args.value, args.timeout, args.dry_run)
        elif args.action == "stop":
            if args.terminate:
                require_runtime(runtime)
                if active_process(runtime):
                    pid = int(json.loads((runtime / "dev-process.json").read_text(encoding="utf-8-sig"))["pid"])
                    print(f"Аварийное завершение собственного проверенного PID {pid}")
                    if not args.dry_run:
                        subprocess.run(["pwsh", "-NoProfile", "-Command", f"Stop-Process -Id {pid}"], check=True)
            else:
                request(runtime, "exit", "", args.timeout, args.dry_run)
                if not args.dry_run:
                    deadline = time.monotonic() + args.timeout
                    while active_process(runtime):
                        if time.monotonic() > deadline:
                            raise UserError("Выход принят, но процесс ещё не завершился; для зависшего клиента используйте stop --terminate.")
                        time.sleep(0.2)
        else:
            globals()[args.action](args, game, runtime, project)
    except (UserError, OSError, ET.ParseError, subprocess.CalledProcessError) as error:
        print(f"Ошибка: {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
