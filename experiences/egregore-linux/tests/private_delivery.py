#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-3.0-or-later
"""Check release boundaries without signing, reading real credentials or uploading anything."""
import json
import os
from pathlib import Path
import subprocess
import sys
from tempfile import TemporaryDirectory
import unittest
from unittest.mock import patch

UPDATES = Path(__file__).resolve().parents[1] / 'updates'
sys.path.insert(0, str(UPDATES))
import daily

PRIVATE = dict(id=1507578495, full_name='EriArk/Egregor', private=True, visibility='private')


class PrivateDelivery(unittest.TestCase):
    def test_installed_client_has_no_public_feed_or_repository(self):
        channel = (UPDATES / 'channel.h').read_text()
        self.assertIn('inline const QString feed{};', channel)
        self.assertIn('inline const QString packages{};', channel)
        for file in ('channel.h', 'launcher.cpp', 'notice.h'):
            text = (UPDATES / file).read_text()
            self.assertNotIn('github.com/', text)
            self.assertNotIn('githubusercontent.com/', text)
        for file in ('launcher.cpp', 'notice.h'):
            self.assertIn('feed.isEmpty() || packages.isEmpty()', (UPDATES / file).read_text())

    def test_no_legacy_publication(self):
        with TemporaryDirectory() as home:
            for command in (['bash', UPDATES / 'package-daily.sh', '--publish'],
                            ['bash', UPDATES / 'finish-daily.sh', '--publish'],
                            ['bash', UPDATES / 'install-daily.sh'],
                            [sys.executable, '-B', UPDATES / 'daily.py', '--ready', home],
                            [sys.executable, '-B', UPDATES / 'daily.py']):
                result = subprocess.run(command, cwd=home, env=dict(os.environ, HOME=home),
                                        stdout=subprocess.PIPE, stderr=subprocess.PIPE)
                self.assertEqual(result.returncode, 2, (command, result.stderr))
            self.assertEqual(list(Path(home).iterdir()), [])

    def test_fail_closed_before_output_or_writes(self):
        for changes in (dict(private=False, visibility='public'), dict(private=False),
                        dict(visibility='public'), dict(id=123), dict(full_name='EriArk/OctoFox-OS')):
            with self.subTest(changes=changes), patch.object(
                    daily, 'call', return_value=json.dumps(dict(PRIVATE, **changes)).encode()) as run:
                with self.assertRaisesRegex(ValueError, 'private'):
                    daily.prepare_private(Path('/no-such-build'))
                with self.assertRaisesRegex(ValueError, 'private'):
                    daily.api('contents/test', {'test': 'test'})
                self.assertEqual(run.call_count, 2)
                for invocation in run.call_args_list:
                    self.assertEqual(invocation.args,
                                     ('gh', 'api', '--hostname', 'github.com', 'repos/EriArk/Egregor'))

    def test_authenticated_private_target(self):
        with patch.object(daily, 'call', return_value=json.dumps(PRIVATE).encode()) as run:
            daily.require_private()
            daily.api('contents/' + daily.FEED, {'content': 'fixture'})
            write = run.call_args
            self.assertEqual(write.args[:5], ('gh', 'api', '--hostname', 'github.com',
                             'repos/EriArk/Egregor/contents/' + daily.FEED))
            self.assertEqual(write.args[5:7], ('--method', 'PUT'))

    def test_private_asset_publication_and_integrity(self):
        files = daily.FILES
        record = {'build': 100, 'news': {'title': 'Fixture', 'lines': ['Test release.']}}
        record.update({platform: {'size': 10, 'sha256': '1'*64} for platform in files})
        tag = 'egregore-test-100'
        commit = '0'*40
        state = dict(target_commitish=commit, prerelease=True, tag_name=tag, draft=True, assets=[])
        calls = []

        def fake(*args, data=None):
            calls.append(args)
            if args[:2] == ('gh', 'api'):
                self.assertEqual(args[2:4], ('--hostname', 'github.com'))
                if args[4] == 'repos/EriArk/Egregor':
                    return json.dumps(PRIVATE).encode()
                if args[4] == 'repos/EriArk/Egregor/releases/7':
                    return json.dumps(state).encode()
                self.assertEqual(args[4], 'repos/EriArk/Egregor/git/ref/tags/'+tag)
                return json.dumps({'object': {'sha': commit}}).encode()
            self.assertEqual(args[:2], ('gh', 'release'))
            self.assertEqual(args[args.index('-R')+1], 'github.com/EriArk/Egregor')
            if args[2] == 'view':
                return b'https://api.github.com/repos/EriArk/Egregor/releases/7'
            if args[2] == 'upload':
                state['assets'] = [dict(name=n, size=10, state='uploaded', digest='sha256:'+'1'*64)
                                   for n in files.values()]
            elif args[2] == 'edit':
                state['draft'] = False
            else:
                self.fail(args)
            return b''

        with patch.object(daily, 'call', side_effect=fake):
            daily.release(Path('/never-read'), commit, record)
            self.assertFalse(state['draft'])
            state['assets'][0]['digest'] = 'invalid'
            with self.assertRaisesRegex(ValueError, 'Upload mismatch'):
                daily.release(Path('/never-read'), commit, record)
        self.assertEqual(sum(a[:3] == ('gh', 'release', 'upload') for a in calls), 1)


if __name__ == '__main__':
    unittest.main()
