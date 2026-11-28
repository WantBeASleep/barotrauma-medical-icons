"""Проверки границ изоляции и протокола без запуска игры."""

import argparse
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest import mock
import xml.etree.ElementTree as ET

import dev_client


class IsolationTests(unittest.TestCase):
    def test_setup_overrides_copied_luacs_policy_and_keeps_sandbox_enabled(self):
        defaults = self.runtime / "LocalMods/2559634234/Config/SettingsShared.xml"
        defaults.parent.mkdir(parents=True)
        defaults.write_text('<Configuration><Settings><Setting Name="CsRunPolicy" Value="Prompt"/><Setting Name="DisableLuaSandbox" Value="True"/></Settings></Configuration>', encoding="utf-8")
        persisted = self.runtime / "Data/Mods/LuaCsForBarotrauma/SettingsData.xml"
        persisted.parent.mkdir(parents=True)
        persisted.write_text('<Configuration><LuaCsForBarotrauma><DisableLuaSandbox Value="True"/><CsRunPolicy Value="Prompt"/><Unrelated Value="preserve"/></LuaCsForBarotrauma></Configuration>', encoding="utf-8")
        dev_client.configure_luacs(self.runtime)
        values = {item.get("Name"): item.get("Value") for item in ET.parse(defaults).findall("./Settings/Setting")}
        self.assertEqual(values, {"CsRunPolicy": "Enabled", "DisableLuaSandbox": "False"})
        values = {item.tag: item.get("Value") for item in ET.parse(persisted).find("LuaCsForBarotrauma")}
        self.assertEqual(values, {"CsRunPolicy": "Enabled", "DisableLuaSandbox": "False", "IsCsEnabledForSession": "True", "Unrelated": "preserve"})
        persisted.unlink()
        dev_client.configure_luacs(self.runtime)
        values = {item.tag: item.get("Value") for item in ET.parse(persisted).find("LuaCsForBarotrauma")}
        self.assertEqual(values, {"CsRunPolicy": "Enabled", "DisableLuaSandbox": "False", "IsCsEnabledForSession": "True"})

    def test_setup_normalizes_all_savepath_spellings(self):
        root = ET.fromstring('<config SavePath="outside" sAvEpAtH="other" language="Russian"/>')
        dev_client.reset_save_path(root)
        self.assertEqual(root.attrib, {"savepath": "", "language": "Russian"})

    def test_start_rejects_case_insensitive_external_and_ambiguous_savepath(self):
        (self.runtime / "DevTools").mkdir()
        (self.runtime / "DevTools/MedicalIconsDevHook.dll").write_bytes(b"fixture")
        (self.runtime / "Barotrauma.dll").write_bytes(b"patched fixture")
        (self.runtime / "save-isolation.json").write_text(json.dumps({"profile": str(self.runtime / "Profile"), "count": 1, "patchedSha256": dev_client.sha(self.runtime / "Barotrauma.dll")}), encoding="utf-8")
        config = self.runtime / "config_player.xml"
        args = argparse.Namespace(dry_run=False, wait=False, timeout=1)
        with mock.patch.object(dev_client, "active_process", return_value=False), mock.patch.object(dev_client, "powershell") as launch, contextlib.redirect_stdout(io.StringIO()):
            for attributes in ('SavePath="../../outside"', 'SavePath="../../outside" savepath=""', 'savepath="" sAvEpAtH="RelativeSave"'):
                with self.subTest(attributes=attributes):
                    config.write_text('<config ' + attributes + '/>', encoding="utf-8")
                    with self.assertRaises(dev_client.UserError):
                        dev_client.start(args, self.game, self.runtime, self.project)
            launch.assert_not_called()
            config.write_text('<config sAvEpAtH="RelativeSave"/>', encoding="utf-8")
            dev_client.start(args, self.game, self.runtime, self.project)
            launch.assert_called_once()

    def setUp(self):
        self.temporary = tempfile.TemporaryDirectory()
        self.addCleanup(self.temporary.cleanup)
        self.base = Path(self.temporary.name)
        self.game = self.base / "game"
        self.game.mkdir()
        (self.game / "Barotrauma.exe").write_bytes(b"fixture")
        self.project = self.base / "project"
        self.project.mkdir()
        (self.project / "filelist.xml").write_text("<contentpackage/>", encoding="utf-8")
        self.runtime = self.game / "Temp/medical-icons-dev21"
        self.runtime.mkdir(parents=True)
        (self.runtime / dev_client.MARKER).write_text(json.dumps({"identity": dev_client.IDENTITY}), encoding="utf-8")
        (self.runtime / "DevIpc").mkdir()

    def test_runtime_outside_named_temp_is_rejected(self):
        args = argparse.Namespace(game_root=self.game, project=self.project, runtime=self.project)
        with self.assertRaises(dev_client.UserError):
            dev_client.paths(args)

    def test_sync_dry_run_preserves_tree_and_real_sync_removes_stale_copy(self):
        target = self.runtime / "LocalMods/medical-icons/Lua"
        target.mkdir(parents=True)
        (target / "old.lua").write_text("старый", encoding="utf-8")
        source = self.project / "Lua"
        source.mkdir()
        (source / "new.lua").write_text("новый", encoding="utf-8")
        args = argparse.Namespace(dry_run=True)
        with contextlib.redirect_stdout(io.StringIO()):
            dev_client.sync(args, self.game, self.runtime, self.project)
        self.assertEqual((target / "old.lua").read_text(encoding="utf-8"), "старый")
        self.assertFalse((target / "new.lua").exists())
        args.dry_run = False
        with contextlib.redirect_stdout(io.StringIO()):
            dev_client.sync(args, self.game, self.runtime, self.project)
        self.assertFalse((target / "old.lua").exists())
        self.assertEqual((target / "new.lua").read_text(encoding="utf-8"), "новый")
        self.assertEqual((source / "new.lua").read_text(encoding="utf-8"), "новый")

    def test_reused_pid_cannot_authorize_stop(self):
        (self.runtime / "dev-process.json").write_text(json.dumps({"pid": 123, "started": "fixture"}), encoding="utf-8")
        result = mock.Mock(stdout=json.dumps({"path": str(self.game / "Barotrauma.exe"), "started": "fixture"}))
        with mock.patch.object(dev_client.subprocess, "run", return_value=result):
            with self.assertRaises(dev_client.UserError):
                dev_client.active_process(self.runtime)

    def test_corrupt_marker_and_process_record_are_rejected_before_process_lookup(self):
        marker = self.runtime / dev_client.MARKER
        marker.write_text("{", encoding="utf-8")
        with self.assertRaises(dev_client.UserError):
            dev_client.require_runtime(self.runtime)
        (self.runtime / "dev-process.json").write_text('{"pid":0}', encoding="utf-8")
        with mock.patch.object(dev_client.subprocess, "run") as process_lookup:
            with self.assertRaises(dev_client.UserError):
                dev_client.active_process(self.runtime)
            process_lookup.assert_not_called()

    def test_request_uses_atomic_file_and_matches_response_id(self):
        ipc = self.runtime / "DevIpc"
        def respond(_delay):
            requests = list(ipc.glob("*.request.json"))
            self.assertEqual(len(requests), 1)
            self.assertFalse(list(ipc.glob("*.request.tmp")))
            payload = json.loads(requests[0].read_text(encoding="utf-8"))
            self.assertEqual(requests[0].stem, payload["id"] + ".request")
            (ipc / (payload["id"] + ".response.json")).write_text(json.dumps({"id": payload["id"], "ok": True, "result": {"phase": "Running"}}), encoding="utf-8")
        with mock.patch.object(dev_client, "active_process", return_value=True), mock.patch.object(dev_client.time, "sleep", side_effect=respond), contextlib.redirect_stdout(io.StringIO()):
            result = dev_client.request(self.runtime, "status", "", 1, False)
        self.assertEqual(result["result"]["phase"], "Running")

    def test_multiline_lua_never_enqueues_request(self):
        with mock.patch.object(dev_client, "active_process", return_value=True):
            with self.assertRaises(dev_client.UserError):
                dev_client.request(self.runtime, "lua", "print(1)\nprint(2)", 1, False)
        self.assertFalse(list((self.runtime / "DevIpc").iterdir()))

    def test_start_archives_only_runtime_crash_and_abandons_old_requests(self):
        tools = self.runtime / "DevTools"
        tools.mkdir()
        (tools / "MedicalIconsDevHook.dll").write_bytes(b"fixture")
        (self.runtime / "Barotrauma.dll").write_bytes(b"patched fixture")
        (self.runtime / "save-isolation.json").write_text(json.dumps({"profile": str(self.runtime / "Profile"), "count": 1, "patchedSha256": dev_client.sha(self.runtime / "Barotrauma.dll")}), encoding="utf-8")
        (self.runtime / "config_player.xml").write_text("<config><contentpackages><regularpackages/></contentpackages></config>", encoding="utf-8")
        crash = self.runtime / ".last_crash.xml"
        crash.write_text("сбой своего процесса", encoding="utf-8")
        original = self.game / ".last_crash.xml"
        original.write_text("профиль владельца", encoding="utf-8")
        pending = self.runtime / "DevIpc/old.request.json"
        pending.write_text("{}", encoding="utf-8")
        args = argparse.Namespace(dry_run=True, wait=False, timeout=1)
        with mock.patch.object(dev_client, "active_process", return_value=False), mock.patch.object(dev_client, "powershell") as launch, contextlib.redirect_stdout(io.StringIO()):
            dev_client.start(args, self.game, self.runtime, self.project)
            self.assertTrue(crash.exists())
            self.assertTrue(pending.exists())
            launch.assert_not_called()
            args.dry_run = False
            dev_client.start(args, self.game, self.runtime, self.project)
            launch.assert_called_once()
        self.assertFalse(crash.exists())
        self.assertFalse(pending.exists())
        archived = list((self.runtime / "DevIpc").glob("previous-crash-*.xml"))
        self.assertEqual(len(archived), 1)
        self.assertEqual(archived[0].read_text(encoding="utf-8"), "сбой своего процесса")
        self.assertEqual(original.read_text(encoding="utf-8"), "профиль владельца")

    def test_start_rejects_unconfirmed_or_changed_runtime_dll(self):
        args = argparse.Namespace(dry_run=False, wait=False, timeout=1)
        with mock.patch.object(dev_client, "active_process", return_value=False), mock.patch.object(dev_client, "powershell") as launch:
            with self.assertRaises(dev_client.UserError):
                dev_client.start(args, self.game, self.runtime, self.project)
            (self.runtime / "Barotrauma.dll").write_bytes(b"unpatched fixture")
            (self.runtime / "save-isolation.json").write_text(json.dumps({"profile": str(self.runtime / "Profile"), "count": 1, "patchedSha256": "0" * 64}), encoding="utf-8")
            with self.assertRaises(dev_client.UserError):
                dev_client.start(args, self.game, self.runtime, self.project)
            launch.assert_not_called()

    def test_start_rejects_external_savepath_and_accepts_relative_inside_runtime(self):
        (self.runtime / "DevTools").mkdir()
        (self.runtime / "DevTools/MedicalIconsDevHook.dll").write_bytes(b"fixture")
        (self.runtime / "Barotrauma.dll").write_bytes(b"patched fixture")
        (self.runtime / "save-isolation.json").write_text(json.dumps({"profile": str(self.runtime / "Profile"), "count": 1, "patchedSha256": dev_client.sha(self.runtime / "Barotrauma.dll")}), encoding="utf-8")
        config = self.runtime / "config_player.xml"
        args = argparse.Namespace(dry_run=False, wait=False, timeout=1)
        with mock.patch.object(dev_client, "active_process", return_value=False), mock.patch.object(dev_client, "powershell") as launch, contextlib.redirect_stdout(io.StringIO()):
            config.write_text('<config savepath="../../outside"><contentpackages><regularpackages/></contentpackages></config>', encoding="utf-8")
            with self.assertRaises(dev_client.UserError):
                dev_client.start(args, self.game, self.runtime, self.project)
            launch.assert_not_called()
            config.write_text('<config savepath="RelativeSave"><contentpackages><regularpackages/></contentpackages></config>', encoding="utf-8")
            dev_client.start(args, self.game, self.runtime, self.project)
            launch.assert_called_once()


if __name__ == "__main__":
    unittest.main()
