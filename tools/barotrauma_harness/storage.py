"""Атомарное хранение, проверенные пути и блокировки отдельных стендов."""
from __future__ import annotations

import contextlib
import hashlib
import json
import os
from pathlib import Path
import shutil
import stat
import time
import uuid

from model import UserError, identifier, read_json


def atomic_json(path: Path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_name(path.name + '.' + uuid.uuid4().hex + '.tmp')
    try:
        temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2), encoding='utf-8')
        os.replace(temporary, path)
    finally:
        temporary.unlink(missing_ok=True)


def sha(path: Path, algorithm='sha256'):
    result = hashlib.new(algorithm)
    with path.open('rb') as stream:
        for block in iter(lambda: stream.read(1024 * 1024), b''):
            result.update(block)
    return result.hexdigest().upper()


def no_links(path: Path):
    path = Path(os.path.abspath(path))
    for candidate in (path, *path.parents):
        if candidate.exists() or candidate.is_symlink():
            if candidate.lstat().st_file_attributes & stat.FILE_ATTRIBUTE_REPARSE_POINT if os.name == 'nt' else candidate.is_symlink():
                raise UserError(f'Ссылки/junction не разрешены: {candidate}')
    return path


def tree_files(root: Path):
    no_links(root)
    for parent, directories, files in os.walk(root, followlinks=False):
        directories[:] = sorted(name for name in directories if name not in {'.git', '__pycache__', '.superpowers'})
        for name in directories + files:
            no_links(Path(parent) / name)
        for name in sorted(files):
            yield Path(parent) / name


def safe_remove(path: Path, root: Path):
    root = no_links(root).resolve()
    path = no_links(path).resolve()
    if path == root or not path.is_relative_to(root):
        raise UserError(f'Удаление за пределами собственного дерева запрещено: {path}')
    if not path.exists():
        return
    if path.is_dir():
        list(tree_files(path))
        shutil.rmtree(path)
    else:
        path.unlink()


class Store:
    def __init__(self, game: Path):
        self.game = no_links(Path(game)).resolve()
        self.root = no_links(self.game / 'Temp/barotrauma-harness')

    def instance(self, name: str):
        return no_links(self.root / identifier(name).lower())

    def read(self, name, owner=None):
        path = self.instance(name)
        data = read_json(path / 'instance.json')
        if data.get('schema') != 1 or data.get('id') != name.lower() or not data.get('uuid'):
            raise UserError('Повреждён маркер стенда.')
        if owner is not None and data.get('owner') != owner:
            raise UserError(f'Стенд {name} принадлежит другому owner: {data.get("owner")}')
        return data

    @contextlib.contextmanager
    def lock(self, name: str, timeout=10):
        identifier(name)
        no_links(self.root)
        locks = self.root / '.locks'
        no_links(locks)
        locks.mkdir(parents=True, exist_ok=True)
        path = no_links(locks / (name.lower() + '.lock'))
        with path.open('a+b') as stream:
            stream.seek(0)
            if not stream.read(1):
                stream.write(b'0')
                stream.flush()
            deadline = time.monotonic() + timeout
            while True:
                try:
                    stream.seek(0)
                    if os.name == 'nt':
                        import msvcrt
                        msvcrt.locking(stream.fileno(), msvcrt.LK_NBLCK, 1)
                    else:
                        import fcntl
                        fcntl.flock(stream.fileno(), fcntl.LOCK_EX | fcntl.LOCK_NB)
                    break
                except OSError:
                    if time.monotonic() >= deadline:
                        raise UserError(f'Стенд {name} занят другой операцией.')
                    time.sleep(.05)
            try:
                yield
            finally:
                stream.seek(0)
                if os.name == 'nt':
                    import msvcrt
                    msvcrt.locking(stream.fileno(), msvcrt.LK_UNLCK, 1)
                else:
                    import fcntl
                    fcntl.flock(stream.fileno(), fcntl.LOCK_UN)
