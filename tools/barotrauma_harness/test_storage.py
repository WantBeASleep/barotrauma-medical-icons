"""Проверки владения и настоящих межпроцессных блокировок."""
import json
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from model import UserError
from storage import Store, atomic_json, safe_remove


class StorageTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.game = Path(self.tmp.name)
        self.store = Store(self.game)

    def test_rejects_escape_and_foreign_owner(self):
        for name in ('../x', '.', 'a/b', 'CON', 'a.', 'x:y'):
            with self.subTest(name=name), self.assertRaises(UserError):
                self.store.instance(name)
        path = self.store.instance('valid')
        path.mkdir(parents=True)
        atomic_json(path / 'instance.json', {'schema': 1, 'id': 'valid', 'owner': 'alice', 'uuid': 'uuid'})
        self.assertEqual(self.store.read('valid', 'alice')['owner'], 'alice')
        with self.assertRaises(UserError):
            self.store.read('valid', 'bob')

    def test_lock_excludes_another_process_and_releases(self):
        command = [sys.executable, '-c',
                   'from pathlib import Path; from storage import Store; import sys; '
                   's=Store(Path(sys.argv[1])); '\
                   '\nwith s.lock("shared", timeout=.15): print("acquired")', str(self.game)]
        with self.store.lock('shared'):
            result = subprocess.run(command, cwd=Path(__file__).parent, capture_output=True, text=True)
            self.assertNotEqual(result.returncode, 0)
        result = subprocess.run(command, cwd=Path(__file__).parent, capture_output=True, text=True)
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_safe_remove_rejects_outside_root(self):
        outside = self.game / 'outside'
        outside.mkdir()
        with self.assertRaises(UserError):
            safe_remove(outside, self.store.root)
        self.assertTrue(outside.exists())


if __name__ == '__main__':
    unittest.main()
