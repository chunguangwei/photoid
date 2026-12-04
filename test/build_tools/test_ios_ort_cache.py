"""Run with python3 -m unittest discover -s test/build_tools."""
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

SCRIPT = Path(__file__).resolve().parents[2] / 'scripts' / 'prepare_ios_ort.py'
ABC = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'


class OrtCacheTest(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.source = self.root / 'Pods'
        self.cache = self.root / 'cache'
        pods = {}
        for name in ['onnxruntime-c', 'onnxruntime-objc']:
            (self.source / name).mkdir(parents=True)
            (self.source / name / 'payload').write_bytes(b'abc')
            pods[name] = {
                'podspec': {'name': name, 'version': '1.30.0',
                            'source': {'http': f'https://download.onnxruntime.ai/pod-archive-{name}-1.30.0.zip'}},
                'files': {'payload': {'type': 'file', 'sha256': ABC}},
            }
        self.manifest = self.root / 'manifest.json'
        self.manifest.write_text(json.dumps({'version': '1.30.0', 'pods': pods}))

    def run_cache(self, *args):
        return subprocess.run([sys.executable, str(SCRIPT),
            '--manifest', str(self.manifest), '--cache-dir', str(self.cache), *args],
            capture_output=True, text=True)

    def prepare(self):
        result = self.run_cache('--from-pods', str(self.source))
        self.assertEqual(result.returncode, 0, result.stderr)

    def test_prepares_verified_cache_without_changing_original_pods(self):
        self.prepare()
        self.assertEqual((self.source / 'onnxruntime-c/payload').read_bytes(), b'abc')
        spec = json.loads((self.cache / 'onnxruntime-c/onnxruntime-c.podspec.json').read_text())
        self.assertEqual(spec['version'], '1.30.0')
        self.assertEqual(self.run_cache().returncode, 0)

    def test_modified_binary_is_rejected_and_not_silently_replaced(self):
        self.prepare()
        target = self.cache / 'onnxruntime-c/payload'
        target.write_bytes(b'changed')
        result = self.run_cache()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn('SHA-256', result.stderr)
        self.assertEqual(target.read_bytes(), b'changed')

    def test_invalid_source_never_publishes_partial_cache(self):
        (self.source / 'onnxruntime-objc/payload').unlink()
        result = self.run_cache('--from-pods', str(self.source))
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.cache.exists())

    def test_source_symlink_outside_package_is_rejected(self):
        target = self.source / 'onnxruntime-c/payload'
        target.unlink()
        outside = self.root / 'outside'
        outside.write_bytes(b'abc')
        target.symlink_to(outside)
        result = self.run_cache('--from-pods', str(self.source))
        self.assertNotEqual(result.returncode, 0)
        self.assertFalse(self.cache.exists())

    def test_changed_podspec_version_is_rejected(self):
        self.prepare()
        target = self.cache / 'onnxruntime-c/onnxruntime-c.podspec.json'
        spec = json.loads(target.read_text())
        spec['version'] = '1.24.0'
        target.write_text(json.dumps(spec))
        self.assertNotEqual(self.run_cache().returncode, 0)


if __name__ == '__main__':
    unittest.main()
