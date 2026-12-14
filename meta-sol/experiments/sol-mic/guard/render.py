#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-only
"""Render the startup hook to stdout from separately reviewed build inputs."""
import argparse
import re
from pathlib import Path

BASE = Path(__file__).resolve().parent


def render(smem_id, checksums):
    if not re.fullmatch('[0-9a-f]{40}', smem_id):
        raise ValueError('expected a lowercase 20-byte smem build ID')
    targets = (BASE / 'targets').read_text().splitlines()
    lines = checksums.splitlines()
    if len(lines) != len(targets):
        raise ValueError('expected one checksum per target')
    for line, target in zip(lines, targets):
        if not re.fullmatch('[0-9a-f]{64}  ' + re.escape(target), line):
            raise ValueError('missing or invalid checksum for ' + target)
    check = "sha256sum -c - >/dev/null <<'HASH'\n" + '\n'.join(lines) + '\nHASH'
    template = (BASE / 'start.sh.in').read_text()
    return template.replace('@SMEM_ID@', smem_id).replace('@VERIFY_TARGETS@', check)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('smem_id')
    parser.add_argument('checksums', type=Path)
    args = parser.parse_args()
    try:
        print(render(args.smem_id, args.checksums.read_text()), end='')
    except (ValueError, OSError) as error:
        parser.error(str(error))
