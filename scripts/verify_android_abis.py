#!/usr/bin/env python3
"""Check that each advertised Flutter APK ABI can load its ONNX runtime."""
import argparse
from pathlib import Path
import struct
import sys
import zipfile


def verify(apk: Path):
    machines = {'armeabi-v7a': 40, 'arm64-v8a': 183, 'x86_64': 62}
    with zipfile.ZipFile(apk) as archive:
        names = set(archive.namelist())
        # Any packaged JNI library can make Android choose that ABI, even if
        # Flutter's own libraries are absent from the same directory.
        abis = sorted({name.split('/')[1] for name in names
                       if name.startswith('lib/') and name.endswith('.so')})
        if not abis:
            raise ValueError('No release Flutter app libraries found')
        for abi in abis:
            for library in ('libapp.so', 'libflutter.so', 'libonnxruntime.so'):
                name = f'lib/{abi}/{library}'
                if name not in names:
                    raise ValueError(f'{abi}: missing {library}')
                with archive.open(name) as stream:
                    header = stream.read(20)
                if len(header) != 20 or header[:4] != b'\x7fELF':
                    raise ValueError(f'{name}: invalid ELF header')
                if header[5] not in (1, 2):
                    raise ValueError(f'{name}: invalid ELF byte order')
                machine = struct.unpack('<H' if header[5] == 1 else '>H',
                                        header[18:20])[0]
                if abi not in machines or machine != machines[abi]:
                    raise ValueError(f'{name}: mismatched ELF machine {machine}')
        return abis


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('apk', type=Path)
    args = parser.parse_args()
    try:
        abis = verify(args.apk)
    except (OSError, ValueError, zipfile.BadZipFile) as error:
        print(f'Android ABI verification failed: {error}', file=sys.stderr)
        return 1
    print('Verified Flutter + ONNX native libraries for: ' + ', '.join(abis))
    return 0


if __name__ == '__main__':
    sys.exit(main())
