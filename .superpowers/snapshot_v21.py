from pathlib import Path
import hashlib, json, shutil, subprocess
source = Path.cwd().resolve()
target = (source.parent / 'barotrauma-medical-icons-worktrees/dev-v2.1').resolve()
assert target.parent == source.parent / 'barotrauma-medical-icons-worktrees'
names = set(subprocess.check_output(['git','ls-files','-z']).decode().split('\0'))
names.update(subprocess.check_output(['git','ls-files','--others','--exclude-standard','-z']).decode().split('\0'))
names.discard('')
manifest = {}
for name in sorted(names):
    original, destination = source / name, target / name
    assert destination.resolve().is_relative_to(target)
    if original.is_file():
        manifest[name] = hashlib.sha256(original.read_bytes()).hexdigest()
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(original, destination)
    else:
        manifest[name] = None
        if destination.is_file(): destination.unlink()
(source / '.superpowers/v21-source-baseline.json').write_text(json.dumps(manifest,indent=2),encoding='utf-8')
print(f'Снимок DEV-базы: {len(manifest)} путей, исходный каталог сохранён.')
