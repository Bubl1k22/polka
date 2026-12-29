import hashlib
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from package_release import stage_release


class DeliveryTests(unittest.TestCase):
    def test_release_contains_only_expected_assets_with_valid_checksums(self):
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            for path, data in [('build/app/outputs/flutter-apk/app-release.apk', b'apk'), ('build/app/outputs/bundle/release/app-release.aab', b'aab'), ('coverage/lcov.info', b'private report')]:
                file = root / path
                file.parent.mkdir(parents=True, exist_ok=True)
                file.write_bytes(data)
            out = root / 'release'
            kwargs = dict(version='1.0.0-dev.42', build=42, commit='a' * 40, branch='main', url='https://example.test/run/42', flutter_version='3.50.3', changes='- Read EPUB')
            stage_release(root, out, **kwargs)
            self.assertEqual({f.suffix for f in out.iterdir()}, {'.apk', '.aab', '.json', '.md', ''})
            self.assertEqual(len(list(out.iterdir())), 5)
            self.assertEqual(json.loads((out / 'build-info.json').read_text())['commit'], 'a' * 40)
            for line in (out / 'SHA256SUMS').read_text().splitlines():
                digest, name = line.split('  ')
                self.assertEqual(digest, hashlib.sha256((out / name).read_bytes()).hexdigest())
            with self.assertRaises(ValueError):
                stage_release(root, out, **kwargs)
            with self.assertRaises(ValueError):
                stage_release(root, root / 'other', **{**kwargs, 'commit': 'not-a-sha'})

    def test_missing_build_artifact_cannot_produce_a_release(self):
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaises(ValueError):
                stage_release(directory, Path(directory) / 'release', version='1.0.0', build=1, commit='a' * 40, branch='main', url='', flutter_version='', changes='')


if __name__ == '__main__':
    unittest.main()
