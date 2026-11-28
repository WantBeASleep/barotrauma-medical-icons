"""Сценарии: ошибки и очистка не должны затрагивать чужие стенды."""
import tempfile
import unittest
from pathlib import Path
from unittest import mock

from model import UserError
from runner import execute_step, run_variant


class RunnerTests(unittest.TestCase):
    def test_failed_lua_and_pending_timeout_are_never_success(self):
        runtime = mock.Mock()
        for result in ({'state': 'failed', 'result': 'assert'}, {'state': 'running', 'timedOut': True}):
            runtime.request.return_value = result
            with self.subTest(result=result), self.assertRaises(UserError):
                execute_step(runtime, {'command': 'lua', 'value': 'assert(false)'}, 1)

    def test_wait_checks_real_status(self):
        runtime = mock.Mock()
        runtime.status.return_value = {'process': {'pid': 1}, 'live': {'screen': 'GameScreen'}}
        result = execute_step(runtime, {'command': 'wait', 'field': 'screen', 'equals': 'GameScreen'}, 1)
        self.assertEqual(result['live']['screen'], 'GameScreen')

    def test_failed_create_never_stops_existing_runtime(self):
        with tempfile.TemporaryDirectory() as directory:
            runtime = mock.Mock()
            runtime.create.side_effect = UserError('существующий чужой ID')
            with mock.patch('runner.Runtime', return_value=runtime):
                result = run_variant(mock.Mock(), 'existing', 'alice', {}, [], 1, Path(directory), False, None)
            self.assertEqual(result['state'], 'failed')
            runtime.stop.assert_not_called()
            runtime.destroy.assert_not_called()


if __name__ == '__main__':
    unittest.main()
