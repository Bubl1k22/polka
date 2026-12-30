import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from package_release import stage_release


class DeliveryTests(unittest.TestCase):
    def setUp(self):
        self.directory = tempfile.TemporaryDirectory()
        self.addCleanup(self.directory.cleanup)
        self.root = Path(self.directory.name)
        self.out = self.root / 'release'
        self.inputs = {
            'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk': b'arm64 apk',
            'build/app/outputs/flutter-apk/app-armeabi-v7a-release.apk': b'arm32 apk',
            'build/app/outputs/flutter-apk/app-x86_64-release.apk': b'x86_64 apk',
            'build/app/outputs/bundle/release/app-release.aab': b'aab',
        }
        for path, data in {
            **self.inputs,
            'build/app/outputs/flutter-apk/app-release.apk': b'stale universal apk',
            'coverage/lcov.info': b'coverage report',
            'build/test-results/test.xml': b'test report',
        }.items():
            file = self.root / path
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_bytes(data)
        self.kwargs = dict(
            version='1.0.0-dev.42', build=42, commit='a' * 40,
            branch='main', url='https://example.test/run/42',
            flutter_version='3.50.3', changes='- Read EPUB',
        )

    def test_release_contains_standalone_apks_per_abi_and_bundle(self):
        stage_release(self.root, self.out, **self.kwargs)
        apks = {
            'arm64-v8a': 'polka-1.0.0-dev.42+42-arm64-v8a.apk',
            'armeabi-v7a': 'polka-1.0.0-dev.42+42-armeabi-v7a.apk',
            'x86_64': 'polka-1.0.0-dev.42+42-x86_64.apk',
        }
        self.assertEqual({file.name for file in self.out.iterdir()}, {
            *apks.values(), 'polka-1.0.0-dev.42+42.aab',
            'build-info.json', 'CHANGELOG.md', 'SHA256SUMS',
        })
        for abi, name in apks.items():
            self.assertEqual(
                (self.out / name).read_bytes(),
                self.inputs[f'build/app/outputs/flutter-apk/app-{abi}-release.apk'],
            )
            self.assertIn(abi, (self.out / 'CHANGELOG.md').read_text())
        info = json.loads((self.out / 'build-info.json').read_text())
        self.assertEqual(info['apk_files'], apks)
        self.assertEqual(info['commit'], 'a' * 40)
        self.assertEqual(info['build_number'], 42)
        sums = (self.out / 'SHA256SUMS').read_text().splitlines()
        self.assertEqual(len(sums), 6)
        for line in sums:
            digest, name = line.split('  ')
            self.assertEqual(digest, hashlib.sha256((self.out / name).read_bytes()).hexdigest())

    def test_missing_or_empty_required_artifact_cannot_produce_a_partial_release(self):
        for path, data in self.inputs.items():
            for state in ('missing', 'empty'):
                with self.subTest(path=path, state=state):
                    file = self.root / path
                    out = self.root / f'release-{file.name}-{state}'
                    if state == 'missing':
                        file.unlink()
                    else:
                        file.write_bytes(b'')
                    try:
                        with self.assertRaises(ValueError):
                            stage_release(self.root, out, **self.kwargs)
                        self.assertFalse(out.exists())
                    finally:
                        file.write_bytes(data)

    def test_existing_staging_directory_is_not_overwritten(self):
        self.out.mkdir()
        marker = self.out / 'previous-release.apk'
        marker.write_bytes(b'keep')
        with self.assertRaises(ValueError):
            stage_release(self.root, self.out, **self.kwargs)
        self.assertEqual({file.name for file in self.out.iterdir()}, {marker.name})
        self.assertEqual(marker.read_bytes(), b'keep')

    def test_invalid_identifiers_cannot_produce_a_release(self):
        for override in ({'commit': 'not-a-sha'}, {'version': '../escape'}, {'build': 0}):
            with self.subTest(override=override), self.assertRaises(ValueError):
                stage_release(self.root, self.out, **{**self.kwargs, **override})
        self.assertFalse(self.out.exists())


if __name__ == '__main__':
    unittest.main()
