#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Stage the checkout offline with stand-ins for the native build tools."""
from contextlib import redirect_stderr
import hashlib
import io
import json
import os
from pathlib import Path
import struct
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import patch

CLIENT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(CLIENT))
import package
from bootstrap import pack


def elf(machine):
    return struct.pack('<6s12xH44x', b'\x7fELF\x02\x01', machine)


class Payload(unittest.TestCase):
    def setUp(self):
        work = tempfile.TemporaryDirectory()
        self.addCleanup(work.cleanup)
        self.root = Path(work.name)
        self.host = self.root/'egregore'
        self.editor = self.root/'editor'
        self.arm = self.root/'linux_release.arm64'
        self.pc = self.root/'linux_release.x86_64'
        self.dest = self.root/'client'
        self.host.write_bytes(elf(183) + b'host')
        self.editor.write_bytes(elf(62) + b'editor')
        self.arm.write_bytes(elf(183) + b'player')
        self.pc.write_bytes(elf(62) + b'player')
        (self.root/'version.txt').write_text('4.7.2.stable\n')
        self.args = ['--engine', str(self.editor), '--build', str(self.root), '--dest', str(self.dest)]
        self.arm_args = self.args + ['--armada-templates', str(self.root)]

    def test_reject_inputs_before_import(self):
        with redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
            package.main(self.arm_args + ['--desktop-templates', str(self.root)])
        with patch('subprocess.run') as run, patch('subprocess.check_output', return_value='4.7.1.stable.test'):
            for binary in (self.host, self.arm):
                original = binary.read_bytes()
                binary.write_bytes(elf(62))
                with self.subTest(name=binary.name), self.assertRaisesRegex(ValueError, 'armada-aarch64'):
                    package.main(self.arm_args)
                binary.write_bytes(original)
            with self.assertRaisesRegex(ValueError, 'matching Godot'):
                package.main(self.arm_args)
            run.assert_not_called()
        self.assertFalse(self.dest.exists())

    def check_project(self, game, armada):
        config = (game/'project.godot').read_text()
        for setting in ('config/name="Egregore"', 'config/custom_user_dir_name="egregore-game"',
                        'egregore/desktop=true', 'run/flush_stdout_on_print=true',
                        'run/main_scene="res://title/main.tscn"'):
            self.assertIn(setting, config)
        news = json.loads((game/'title/news.json').read_text())
        self.assertLessEqual(news['build'], int((CLIENT/'updates/build.txt').read_text()))
        self.assertEqual(news['sha256'], hashlib.sha256((game/'title/news.jpg').read_bytes()).hexdigest())
        self.assertIn('importer="keep"', (game/'title/news.jpg.import').read_text())
        self.assertIn('ResourceLoader.exists(MARKET_SCRIPT)', (game/'scripts/egregore_flight.gd').read_text())
        self.assertIn('root.path_join("godot.pck")', (game/'scripts/companion_voice.gd').read_text())
        self.assertFalse(any(game.rglob('*.gdshader')))
        preset = (game/'export_presets.cfg').read_text()
        for token in ('script_export_mode=2', '*.json,title/news.jpg', '*.py,*.pyc', '*.gdshader,*.gdshaderinc'):
            self.assertIn(token, preset)
        records = (game/'addons/avatar/world_records.gd').read_text()
        voice = (game/'addons/avatar/comms/fluxer_voice.gd').read_text()
        if armada:
            self.assertIn('renderer/rendering_method="mobile"', config)
            self.assertNotIn('forward_plus', config)
            self.assertIn('textures/vram_compression/import_etc2_astc=true', config)
            for token in ('architecture="arm64"', 'etc2_astc=true', 's3tc_bptc=false', 'comms/voice.html'):
                self.assertIn(token, preset)
            for token in ('TrainerOS/platform/records', 'venv/bin/python', 'secure-channel.py"',
                          'TRAINEROS_RECORD_HELPER', 'TRAINEROS_RECORD_PYTHON'):
                self.assertIn(token, records)
            self.assertIn('traineros-voice/bin/python', voice)
            self.assertIn('/var/opt/traineros/integrations/fluxer-voice.py', voice)
            for token in ('../records', '../voice', 'architecture_name()=="x86_64"'):
                self.assertNotIn(token, records + voice)
            self.assertIn('get_base_dir().path_join("records")', records)
            self.assertIn('secure-channel.pyc', records)
            self.assertIn('field_voice.pyc', voice)
        else:
            self.assertIn('renderer/rendering_method="forward_plus"', config)
            self.assertEqual(preset, (CLIENT/'tools/desktop_preset.cfg').read_text())
            self.assertIn('secure-channel.pyc', records)
            self.assertIn('field_voice.pyc', voice)

    def stage(self, armada, *, pck=b'GDPC' + bytes(60)):
        steps = []

        def runtime(folder, target):
            interpreter = folder/'records/python3'
            interpreter.parent.mkdir()
            interpreter.write_bytes(elf(183 if target == 'armada' else 62))
            interpreter.chmod(0o755)
            (folder/'records/lib/python3.13/site-packages').mkdir(parents=True)

        def run(cmd, **kwargs):
            if cmd[0] == self.root/'egregore_avatar_pack':
                steps.append('avatar')
                cmd[2].mkdir()
                (cmd[2]/'manifest.json').write_bytes((cmd[1]/'manifest.json').read_bytes())
            elif cmd[-1] == CLIENT/'tools/compile_workers.py':
                self.assertEqual(cmd[-4].parts[-2:], ('records', 'python3'))
                self.assertEqual(cmd[:-4], ['test-qemu', '-L', '/cross root'] if armada else [])
                records = cmd[-4].parent
                modules = records/'lib/python3.13/site-packages'
                for path in (records/'secure-channel', records/'field_voice',
                             modules/'voice_audio', modules/'voice_presence'):
                    path.with_suffix('.pyc').write_bytes(b'test')
                steps.append('workers')
            else:
                initial = cmd[4] == '--import' or cmd[-1] == CLIENT/'tools/bake_coasts.gd'
                expected = cmd[3].parent/'godot' if initial and not armada else self.editor
                self.assertEqual(cmd[:3], [expected, '--headless', '--path'])
                steps.append(cmd[5].name if cmd[4] == '--script' else cmd[4])
                if cmd[4] == '--export-pack':
                    self.assertEqual(cmd[5], 'Egregore Armada' if armada else 'Egregore Desktop')
                    self.check_project(cmd[3], armada)
                    cmd[6].write_bytes(pck)
            return subprocess.CompletedProcess(cmd, 0, stdout='')

        with (patch.dict(os.environ, OCTOFOX_BAZAAR_BUNDLE=str(package.repo/'vendor/market'),
                         EGREGORE_ARMADA_RUNNER='test-qemu -L "/cross root"'),
              patch('transport.bundle', side_effect=runtime) as bundle, patch('subprocess.run', side_effect=run),
              patch('subprocess.check_output', return_value='4.7.2.stable.test\n') as version):
            package.main(self.arm_args if armada else self.args + ['--desktop-templates', str(self.root)])
            version.assert_called_once_with([self.editor, '--version'], text=True)
            bundle.assert_called_once()
            self.assertEqual(bundle.call_args.args[1], 'armada' if armada else 'linux')
        self.assertEqual(steps, ['avatar', '--import', 'bake_coasts.gd', 'pack_shaders.gd',
                                 '--editor', '--export-pack', 'workers'])
        self.assertEqual((self.dest/'egregore').read_bytes(), self.host.read_bytes())
        self.assertEqual((self.dest/'godot').read_bytes(), (self.arm if armada else self.pc).read_bytes())
        self.assertTrue(os.access(self.dest/'godot', os.X_OK))
        for name in ('avatar/manifest.json', 'egregore.svg', 'LICENSE', 'LICENSING.md', 'THIRD_PARTY_NOTICES.md',
                     'licenses/avatar.md', 'licenses/GODOT-LICENSE.txt', 'licenses/market/LICENSE'):
            self.assertTrue((self.dest/name).is_file(), name)
        for name in ('game', '.egregore-bundle', 'egregore-launcher', 'egregore_avatar_pack', 'install.py'):
            self.assertFalse((self.dest/name).exists(), name)

    def test_armada_payload(self):
        self.stage(True)
        self.assertTrue(os.access(self.dest/'egregore', os.X_OK))
        self.assertTrue((self.dest/'licenses/LICENSE.livekit.txt').is_file())
        self.assertTrue((self.dest/'DELIVERY.txt').is_file())
        self.assertTrue(os.access(self.dest/'records/python3', os.X_OK))
        self.assertFalse((self.dest/'voice').exists())
        doc, _, _ = pack.package(self.dest, None, 65, target='armada-aarch64')
        self.assertEqual(doc['target'], 'armada-aarch64')
        self.assertEqual(next(f['role'] for f in doc['files'] if f['name']=='records/python3'), 'runtime')
        program = self.dest/'records/python3'
        program.chmod(0o644)
        with self.assertRaisesRegex(ValueError, 'executable'):
            pack.package(self.dest, None, 65, target=pack.ARMADA)
        program.chmod(0o755)
        program.write_bytes(elf(62))
        with self.assertRaisesRegex(ValueError, 'armada-aarch64'):
            pack.package(self.dest, None, 65, target=pack.ARMADA)
        program.write_bytes(elf(183))
        (self.dest/'records/field_voice.pyc').write_bytes(b'')
        with self.assertRaisesRegex(ValueError, 'Incomplete'):
            pack.package(self.dest, None, 65, target=pack.ARMADA)

    def test_failed_export_leaves_no_partial_bundle(self):
        before = set(self.root.iterdir())
        with self.assertRaisesRegex(ValueError, 'compiled Godot export'):
            self.stage(True, pck=b'')
        self.assertEqual(set(self.root.iterdir()), before)

    def test_desktop_payload(self):
        self.host.write_bytes(elf(62) + b'host')
        self.stage(False)
        self.assertEqual(pack.package(self.dest, None, 65)[0]['target'], 'linux-x86_64')

    def test_unpacked_linux_keeps_launcher_and_keychain(self):
        self.host.write_bytes(elf(62))
        (self.root/'egregore-launcher').write_bytes(elf(62))
        library, notice = self.root/'keychain', self.root/'notice'
        library.write_bytes(elf(62))
        notice.write_text('QtKeychain test')
        with (patch.dict(os.environ, OCTOFOX_BAZAAR_BUNDLE=str(package.repo/'vendor/market')),
              patch('transport.bundle') as bundle,
              patch('subprocess.run', return_value=subprocess.CompletedProcess([], 0, stdout='')) as run):
            package.main(self.args + ['--keychain', str(library), '--keychain-notice', str(notice)])
        bundle.assert_called_once_with(self.dest, 'linux')
        for name in ('egregore-launcher', 'Egregore', 'install.py', 'game/project.godot',
                     'lib/libqt6keychain.so.1', 'game/licenses/QtKeychain.txt', '.egregore-bundle'):
            self.assertTrue((self.dest/name).is_file(), name)
        self.assertFalse((self.dest/'godot.pck').exists())
        self.assertEqual([call.args[0][1].name for call in run.call_args_list if call.args[0][0] == 'ldd'],
                         ['egregore', 'egregore-launcher', 'godot'])


if __name__ == '__main__':
    unittest.main(verbosity=2)
