# SPDX-License-Identifier: GPL-2.0-only
"""Exercise startup and rearm with temporary files and no real module commands."""
from pathlib import Path
import subprocess
import tempfile
import unittest

GUARD = Path(__file__).resolve().parents[1] / 'guard'


class BootGuardTest(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)
        self.bin = self.root / 'bin'
        self.bin.mkdir()
        self.boot = self.root / 'boot'
        self.boot.write_text('today\n')
        self.d = self.root / 'sol-board'
        self.d.mkdir(mode=0o700)
        self.armed = self.d / 'armed'
        self.spent = self.d / 'spent'
        self.marker = self.root / 'pass'
        self.armed.write_text('yesterday\n')
        self.module = self.root / 'module'
        for name, text in {
            'id': 'echo 0', 'stat': 'echo 0:700', 'sleep': ':', 'sync': ':',
            'sha256sum': 'exit "${BAD_HASH:-0}"', 'systemctl': 'exit "${BAD_UNIT:-0}"',
            'su': 'if [ -e tick ]; then echo "${SECOND:-stable}"; else touch tick; echo stable; fi',
            'insmod': f'mkdir "{self.module}" && echo hit >> calls',
            'rmmod': f'rmdir "{self.module}"',
        }.items():
            path = self.bin / name
            path.write_text('#!/bin/sh\n' + text + '\n')
            path.chmod(0o700)

    def script(self, name):
        text = (GUARD / ('start.sh.in' if name == 'start.sh' else name)).read_text()
        if name == 'start.sh':
            # Replace only the hardware preflight and sysfs reads.
            text = (text[:text.index('grep -qx ID=')] +
                    '[ "${BAD_DEVICE:-0}" = 0 ] || exit 11\n' +
                    text[text.index('echo sol-board=preflight-ok'):])
            text = text.replace('$(cat /sys/module/sol_board_trial/parameters/result)',
                                '${RESULT:-9}')
        else:
            text = text.replace('grep -qx running /sys/class/remoteproc/remoteproc0/state', 'true')
            text = text.replace('/sys/bus/platform/devices/6080000.remoteproc-mss/driver',
                                str(self.root / 'unbound'))
        return (text.replace('/etc/sol-board', str(self.d))
                .replace('/run/sol-board-published', str(self.marker))
                .replace('/proc/sys/kernel/random/boot_id', str(self.boot))
                .replace('/sys/module/sol_board_trial', str(self.module)))

    def run_hook(self, name='start.sh', **env):
        return subprocess.run(['sh', '-s'], cwd=self.root, input=self.script(name),
                              env={'PATH': f'{self.bin}:/usr/bin:/bin', **env},
                              capture_output=True, text=True)

    def test_next_boot_requires_stable_health(self):
        self.assertEqual(self.run_hook().returncode, 0)
        self.assertTrue(self.spent.exists() and self.marker.exists())
        self.assertFalse(self.armed.exists() or self.module.exists())
        self.assertEqual(self.run_hook('health.sh').returncode, 0)
        self.assertEqual(self.armed.read_text(), self.boot.read_text())
        self.assertFalse(self.spent.exists())

    def test_interrupted_boot_never_retries(self):
        self.run_hook()
        self.marker.unlink()
        self.boot.write_text('tomorrow\n')
        self.run_hook()
        self.assertNotEqual(self.run_hook('health.sh').returncode, 0)
        self.assertFalse(self.armed.exists())
        self.assertEqual((self.d / 'calls').read_text(), 'hit\n')

    def test_occupied_or_verify_failure_disables(self):
        for code in ('0', '1', '2', '3', '4', '5', '7'):
            with self.subTest(code=code):
                self.run_hook(RESULT=code)
                self.assertTrue(self.spent.exists())
                self.assertFalse(self.armed.exists() or self.marker.exists())
                self.spent.rename(self.armed)

    def test_old_boot_token_or_restart_disables(self):
        self.run_hook()
        self.assertNotEqual(self.run_hook('health.sh', SECOND='changed').returncode, 0)
        self.assertNotEqual(self.run_hook('health.sh', BAD_UNIT='1').returncode, 0)
        self.assertNotEqual(self.run_hook('health.sh', BAD_HASH='1').returncode, 0)
        self.boot.write_text('tomorrow\n')
        self.assertNotEqual(self.run_hook('health.sh').returncode, 0)
        self.assertFalse(self.armed.exists())

    def test_no_insertion_after_mismatch(self):
        for error in ({'BAD_HASH': '1'}, {'BAD_DEVICE': '1'}):
            self.assertNotEqual(self.run_hook(**error).returncode, 0)
            self.assertFalse(self.armed.exists())
            self.spent.rename(self.armed)
        self.armed.write_text(self.boot.read_text())
        self.assertNotEqual(self.run_hook().returncode, 0)
        self.assertFalse((self.d / 'calls').exists())


class RenderTest(unittest.TestCase):
    def test_strict_target_list(self):
        import runpy
        render = runpy.run_path(str(GUARD / 'render.py'))['render']
        targets = (GUARD / 'targets').read_text().splitlines()
        sums = ['a'*64 + '  ' + name for name in targets]
        build_id = 'b'*40
        script = render(build_id, '\n'.join(sums))
        subprocess.run(['sh', '-n'], input=script, text=True, check=True)
        self.assertIn(build_id, script)
        self.assertIn('\n'.join(sums), script)
        self.assertNotIn('@VERIFY_TARGETS@', script)
        for bad in [sums[:-1], sums[::-1], sums + sums, ['HASH'] + sums[1:]]:
            with self.assertRaises(ValueError):
                render(build_id, '\n'.join(bad))
        with self.assertRaises(ValueError):
            render('not-a-build-id', '\n'.join(sums))
