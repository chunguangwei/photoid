#!/usr/bin/env python3
"""Verify or prepare the pinned local ONNX Runtime 1.30.0 CocoaPods cache.

No network requests, dependency upgrades or TLS overrides. Large SDK files stay
outside Git; the checked-in manifest pins every SDK file and the original specs.
"""
import argparse
import hashlib
import json
from pathlib import Path, PurePosixPath
import shutil
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
VERSION = '1.30.0'
PODS = {'onnxruntime-c', 'onnxruntime-objc'}


def entries(root):
    found = {}
    for path in root.rglob('*'):
        if path.name == '.DS_Store':
            continue
        rel = path.relative_to(root).as_posix()
        if path.is_symlink():
            found[rel] = {'type': 'symlink', 'target': path.readlink().as_posix()}
        elif path.is_file():
            found[rel] = {'type': 'file'}
        elif not path.is_dir():
            raise ValueError(f'Unsupported cache entry: {rel}')
    return found


def verify_sdk(root, expected, spec_name=None):
    if not root.is_dir():
        raise ValueError(f'Missing SDK directory: {root}')
    actual = entries(root)
    if spec_name:
        actual.pop(spec_name, None)
    if actual.keys() != expected.keys():
        raise ValueError(f'SDK file list mismatch: {root.name}')
    anchor = root.resolve()
    for rel, record in expected.items():
        relative = PurePosixPath(rel)
        if relative.is_absolute() or '..' in relative.parts or str(relative) != rel:
            raise ValueError(f'Unsafe manifest path: {rel}')
        path = root / rel
        if not path.resolve().is_relative_to(anchor):
            raise ValueError(f'SDK link escapes package: {rel}')
        if actual[rel]['type'] != record['type']:
            raise ValueError(f'SDK entry type mismatch: {rel}')
        if record['type'] == 'symlink':
            if actual[rel]['target'] != record['target'] or not path.exists():
                raise ValueError(f'SDK symlink mismatch: {rel}')
        elif record['type'] == 'file':
            digest = hashlib.sha256()
            with path.open('rb') as source:
                for block in iter(lambda: source.read(1024 * 1024), b''):
                    digest.update(block)
            if digest.hexdigest() != record['sha256']:
                raise ValueError(f'SHA-256 mismatch: {root.name}/{rel}')
        else:
            raise ValueError(f'Unsupported manifest entry: {rel}')


def verify_cache(cache, manifest):
    for name, pod in manifest['pods'].items():
        root = cache / name
        spec_name = f'{name}.podspec.json'
        verify_sdk(root, pod['files'], spec_name)
        path = root / spec_name
        if path.is_symlink() or json.loads(path.read_text()) != pod['podspec']:
            raise ValueError(f'Podspec mismatch: {name}')


def prepare(cache, source, manifest):
    if cache.exists():
        verify_cache(cache, manifest)
        return
    for name, pod in manifest['pods'].items():
        verify_sdk(source / name, pod['files'])
    cache.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix='.ort-stage-', dir=cache.parent) as temp:
        stage = Path(temp) / 'cache'
        for name, pod in manifest['pods'].items():
            shutil.copytree(source / name, stage / name, symlinks=True)
            (stage / name / f'{name}.podspec.json').write_text(
                json.dumps(pod['podspec'], indent=2) + '\n')
        verify_cache(stage, manifest)
        stage.rename(cache)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--from-pods', type=Path,
                        help='copy the previously installed SDKs from this Pods directory')
    parser.add_argument('--cache-dir', type=Path,
                        default=ROOT / 'ios' / '.ort-cache' / VERSION)
    parser.add_argument('--manifest', type=Path,
                        default=ROOT / 'ios' / 'onnxruntime-cache-manifest.json')
    args = parser.parse_args()
    try:
        manifest = json.loads(args.manifest.read_text())
        if manifest['version'] != VERSION or set(manifest['pods']) != PODS:
            raise ValueError('Expected the pinned ONNX Runtime 1.30.0 manifest')
        for name, pod in manifest['pods'].items():
            if pod['podspec']['name'] != name or pod['podspec']['version'] != VERSION:
                raise ValueError(f'Podspec version/name mismatch: {name}')
        if args.from_pods:
            prepare(args.cache_dir, args.from_pods, manifest)
        else:
            verify_cache(args.cache_dir, manifest)
        print(f'Verified ONNX Runtime {VERSION}: {args.cache_dir}')
        return 0
    except (OSError, ValueError, KeyError, TypeError) as error:
        print(f'ONNX Runtime cache unavailable: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
