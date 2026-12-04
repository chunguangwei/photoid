#!/usr/bin/env python3
"""Reject an iOS app whose static ONNX entry point isn't visible to Dart FFI."""
import argparse
from pathlib import Path
import plistlib
import re
import subprocess
import sys


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('app', type=Path, help='path to the built .app bundle')
    args = parser.parse_args()
    try:
        info = plistlib.loads((args.app / 'Info.plist').read_bytes())
        binary = args.app / info['CFBundleExecutable']
        exports = subprocess.check_output(
            ['xcrun', 'dyld_info', '-exports', str(binary)], text=True)
        if not re.search(r'\s_OrtGetApiBase(?:\s|$)', exports):
            raise ValueError('Missing OrtGetApiBase export; Dart DynamicLibrary.process() cannot load ONNX Runtime')
        print(f'Verified OrtGetApiBase export: {binary}')
        return 0
    except (OSError, ValueError, KeyError, subprocess.CalledProcessError) as error:
        print(f'ONNX Runtime FFI export check failed: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
