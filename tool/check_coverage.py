#!/usr/bin/env python3
"""Enforce overall and core line coverage from Flutter's LCOV report."""
import argparse
from pathlib import Path
import sys


def coverage(path):
    files = {}
    current = None
    for line in Path(path).read_text().splitlines():
        if line.startswith('SF:'):
            current = line[3:].replace('\\', '/')
            files.setdefault(current, {})
        elif line.startswith('DA:') and current:
            number, count, *_ = line[3:].split(',')
            lines = files[current]
            lines[int(number)] = lines.get(int(number), False) or int(count) > 0
    return files


# Const-only definitions have no executable lines in the VM coverage report.
NON_EXECUTABLE = {'lib/constants/app_colors.dart'}


def check(files, overall=85, core=95, source_files=None):
    groups = {'overall': [], 'core': []}
    for name, lines in files.items():
        if not name.startswith('lib/'):
            continue
        groups['overall'].extend(lines.values())
        if name.startswith(('lib/services/', 'lib/models/')):
            groups['core'].extend(lines.values())
    success = True
    if source_files is not None:
        missing = set(source_files) - NON_EXECUTABLE - files.keys()
        if missing:
            print('Sources absent from LCOV: ' + ', '.join(sorted(missing)))
            success = False
    for group, values in groups.items():
        percent = 100 * sum(values) / len(values) if values else 0
        minimum = overall if group == 'overall' else core
        print(f'{group}: {sum(values)}/{len(values)} lines ({percent:.2f}%), minimum {minimum}%')
        success &= bool(values) and percent >= minimum
    return success


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('lcov', nargs='?', default='coverage/lcov.info')
    args = parser.parse_args()
    sources = [path.as_posix() for path in Path('lib').rglob('*.dart')]
    sys.exit(0 if check(coverage(args.lcov), source_files=sources) else 1)
