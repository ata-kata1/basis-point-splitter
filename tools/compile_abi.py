#!/usr/bin/env python3
'''Compile the splitter contract and emit ABI/bytecode artifacts.'''

from __future__ import annotations

import argparse
import json
import subprocess
import sys
from pathlib import Path


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--source', default='src/BasisPointFeeSplitter.sol')
    parser.add_argument('--out', default='build')
    parser.add_argument('--solc', default='solc')
    parser.add_argument('--quiet', action='store_true')
    parser.add_argument('--check', action='store_true')
    return parser.parse_args(argv)


def run_solc(solc: str, source: Path, out: Path) -> None:
    command = [solc, '--bin', '--abi', str(source), '-o', str(out), '--overwrite']
    completed = subprocess.run(command, capture_output=True, text=True)
    if completed.returncode != 0:
        sys.stderr.write(completed.stderr or completed.stdout)
        raise SystemExit(1)
    if not out.exists():
        raise SystemExit(1)


def write_manifest(out: Path, source: Path) -> None:
    stem = source.stem
    abi_path = out / f'{stem}.abi'
    bin_path = out / f'{stem}.bin'
    if not abi_path.exists() or not bin_path.exists():
        raise SystemExit(1)
    abi = json.loads(abi_path.read_text())
    (out / f'{stem}.abi.json').write_text(json.dumps(abi, indent=2) + '\n')


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    source = Path(args.source)
    out = Path(args.out)
    if not source.exists():
        print(f'missing source: {source}', file=sys.stderr)
        return 1
    out.mkdir(parents=True, exist_ok=True)
    run_solc(args.solc, source, out)
    if not args.check:
        write_manifest(out, source)
    if not args.quiet:
        print(f'compiled {source}')
        if not args.check:
            print(f'wrote {out / (source.stem + ".abi.json")}')
            print(f'wrote {out / (source.stem + ".bin")}')
    return 0


if __name__ == '__main__':
    raise SystemExit(main())
