#!/usr/bin/env python3
"""Stage only installable Android artifacts, provenance and release notes."""
import argparse
from datetime import datetime, timezone
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess


APK_ARCHITECTURES = {
    'arm64-v8a': 'ARM 64-bit Android devices',
    'armeabi-v7a': 'ARM 32-bit Android devices',
    'x86_64': 'x86-64 Android devices and emulators',
}


def stage_release(root, destination, *, version, build, commit, branch, url, flutter_version, changes):
    if not re.fullmatch(r'[0-9a-f]{40}', commit):
        raise ValueError('A full commit SHA is required')
    if not re.fullmatch(r'[A-Za-z0-9.+-]+', version) or build < 1:
        raise ValueError('Invalid release version or build number')
    destination = Path(destination)
    if destination.exists() and any(destination.iterdir()):
        raise ValueError('Release staging directory must be empty')
    root = Path(root)
    apk_files = {
        abi: f'polka-{version}+{build}-{abi}.apk'
        for abi in APK_ARCHITECTURES
    }
    inputs = {
        name: root / f'build/app/outputs/flutter-apk/app-{abi}-release.apk'
        for abi, name in apk_files.items()
    }
    inputs.update({
        f'polka-{version}+{build}.aab': root / 'build/app/outputs/bundle/release/app-release.aab',
    })
    for source in inputs.values():
        if not source.is_file() or source.stat().st_size == 0:
            raise ValueError(f'Missing or empty build artifact: {source}')
    destination.mkdir(parents=True, exist_ok=True)
    for name, source in inputs.items():
        shutil.copyfile(source, destination / name)
    info = dict(application='Polka', version=version, build_number=build,
                commit=commit, branch=branch, workflow_url=url,
                flutter_version=flutter_version, apk_files=apk_files,
                built_at=datetime.now(timezone.utc).isoformat())
    (destination / 'build-info.json').write_text(json.dumps(info, indent=2) + '\n')
    notes = f'# Polka {version}+{build}\n\nCommit: `{commit}`\n\n{changes.strip()}\n\n'
    notes += '## Android downloads\n\nChoose one standalone APK matching your device architecture:\n\n'
    for abi, description in APK_ARCHITECTURES.items():
        notes += f'- `{apk_files[abi]}`: {description}.\n'
    notes += '\nAAB: upload to a distribution service such as Google Play.\n'
    notes += 'This is an automatic development release from main.\n'
    (destination / 'CHANGELOG.md').write_text(notes)
    sums = []
    for asset in sorted(destination.iterdir()):
        sums.append(f'{hashlib.sha256(asset.read_bytes()).hexdigest()}  {asset.name}\n')
    (destination / 'SHA256SUMS').write_text(''.join(sums))


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--root', default='.')
    parser.add_argument('--output', default='build/release-assets')
    parser.add_argument('--version', required=True)
    parser.add_argument('--build', type=int, required=True)
    parser.add_argument('--commit', required=True)
    parser.add_argument('--branch', required=True)
    parser.add_argument('--url', required=True)
    args = parser.parse_args()
    flutter = json.loads(subprocess.check_output(['flutter', '--version', '--machine'], text=True))
    # The push's commit messages are already in git, never interpreted by a shell.
    changes = subprocess.check_output(['git', 'log', '-12', '--format=- %s (%h)', args.commit], text=True)
    stage_release(args.root, args.output, version=args.version, build=args.build,
                  commit=args.commit, branch=args.branch, url=args.url,
                  flutter_version=flutter['frameworkVersion'], changes=changes)
