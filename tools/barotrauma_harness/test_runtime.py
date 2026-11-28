"""Границы runtime: dry-run, чужой владелец и протокол поздних результатов."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock

from model import UserError, load_profile
from storage import Store, atomic_json
from runtime import Runtime, copy_tree


class RuntimeTests(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.game = Path(self.tmp.name) / 'game'
        self.game.mkdir()
        (self.game / 'Barotrauma.exe').touch()
        self.profile = load_profile({'schema': 1, 'game': str(self.game)})
        self.store = Store(self.game)
        self.runtime = Runtime(self.store, 'test', 'alice')

    def marker(self):
        self.runtime.path.mkdir(parents=True)
        meta = {'schema': 1, 'id': 'test', 'uuid': 'fixture', 'owner': 'alice',
                'ready': True, 'profile': self.profile, 'session': 'session'}
        atomic_json(self.runtime.path / 'instance.json', meta)
        return meta

    def test_create_dry_run_never_creates_store(self):
        self.runtime.create(self.profile, dry_run=True)
        self.assertFalse(self.store.root.exists())

    def test_foreign_owner_cannot_stop_even_in_dry_run(self):
        self.marker()
        with self.assertRaises(UserError), mock.patch('runtime.native') as native:
            Runtime(self.store, 'test', 'bob').stop(dry_run=True)
        native.assert_not_called()

    def test_start_rejects_external_and_ambiguous_savepath_before_native(self):
        self.marker()
        for attributes in ('SavePath="outside"', 'savepath="" SavePath=""'):
            (self.runtime.path / 'config_player.xml').write_text('<config '+attributes+'/>')
            with self.subTest(attributes=attributes), mock.patch.object(self.runtime, 'process', return_value=None), \
                    mock.patch.object(self.runtime, 'verify_snapshot'), mock.patch('runtime.native') as native:
                with self.assertRaises(UserError):
                    self.runtime.start(dry_run=True)
                native.assert_not_called()

    def test_result_rejects_path_traversal_and_exposes_pending_request(self):
        self.marker()
        with self.assertRaises(UserError):
            self.runtime.result('../../outside')
        request_id = '00000000000000000001-' + 'a'*32
        atomic_json(self.runtime.path / 'Ipc' / (request_id+'.state.json'),
                    {'id': request_id, 'state': 'running', 'session': 'session'})
        self.assertEqual(self.runtime.result(request_id)['state'], 'running')

    def test_destroy_requires_explicit_confirmation_and_stopped_process(self):
        self.marker()
        with self.assertRaises(UserError):
            self.runtime.destroy(False)
        with mock.patch.object(self.runtime, 'process', return_value={'pid': 4}):
            with self.assertRaises(UserError):
                self.runtime.destroy(True)
        self.assertTrue(self.runtime.path.exists())

    def test_failed_exit_request_cannot_report_successful_stop(self):
        self.marker()
        with mock.patch.object(self.runtime, 'process', return_value={'pid': 1}), \
                mock.patch.object(self.runtime, '_request', return_value={'state': 'failed', 'result': 'busy'}):
            with self.assertRaises(UserError):
                self.runtime.stop()

    def test_recovery_requires_stopped_process_and_exact_previous_owner(self):
        self.marker()
        with mock.patch.object(self.runtime, 'process', return_value={'pid': 1}):
            with self.assertRaises(UserError):
                self.runtime.recover('alice')
        with mock.patch.object(self.runtime, 'process', return_value=None):
            with self.assertRaises(UserError):
                self.runtime.recover('bob')
            other = Runtime(self.store, 'test', 'new-owner')
            with mock.patch.object(other, 'process', return_value=None):
                other.recover('alice')
        self.assertEqual(self.store.read('test')['owner'], 'new-owner')

    def test_snapshot_refuses_source_changed_during_copy(self):
        import shutil
        source = self.game / 'source'
        source.mkdir()
        item = source / 'code.lua'
        item.write_text('old')
        original_copy = shutil.copy2
        def mutate(src, dst):
            original_copy(src, dst)
            item.write_text('new')
        with mock.patch('runtime.shutil.copy2', side_effect=mutate):
            with self.assertRaises(UserError):
                copy_tree(source, self.game / 'copied')


if __name__ == '__main__':
    unittest.main()
