#!/usr/bin/env python3
"""Verify the delivered ZIP and executable contain identical production bytes."""
from pathlib import Path
from zipfile import ZipFile
import argparse
import importlib.util
import hashlib
import json
import sys
root=Path(__file__).resolve().parents[1]
sys.path.insert(0,str(root/'tools'))
from release_manifest import production_files, version, check_allowed
spec=importlib.util.spec_from_file_location('installer_build',root/'installer/build.py')
build=importlib.util.module_from_spec(spec);spec.loader.exec_module(build)
parser=argparse.ArgumentParser(description=__doc__)
parser.add_argument('archive',type=Path)
parser.add_argument('exe',type=Path)
parser.add_argument('--signed',action='store_true',required=True)
args=parser.parse_args()
archive,exe=args.archive,args.exe
build.verify_signed(exe)
print('PASS: signtool verified the Restart Labs LLC signing chain and timestamp')
expected=production_files()
with ZipFile(archive) as z:
    assert z.testzip() is None
    assert set(z.namelist())==set(expected)|{'INSTALL.txt'}
    assert z.read('INSTALL.txt')==(root/'INSTALL.txt').read_bytes()
    for name, body in expected.items(): assert z.read(name)==body,name
    assert not any(n.lower().endswith('.exe') for n in z.namelist())
    check_allowed(z.namelist())  # CurseForge extension rule
payload=build.unpack(exe.read_bytes())
assert payload['VERSION'].decode()==version()
assert {n:b for n,b in payload.items() if n.startswith('BetterSpellWheel/')}==expected
assert set(payload)==set(expected)|{'VERSION','dwmapi.dll','UE4SS.dll','UE4SS-settings.ini','UE4SS-LICENSE.txt'}
manifest=json.loads(exe.with_suffix('.manifest.json').read_text())
assert manifest=={k:hashlib.sha256(v).hexdigest() for k,v in payload.items()}
for name in ('UE4SS.dll','dwmapi.dll'):
    dll=payload[name]
    assert dll[:2]==b'MZ' and build.payload_len(dll)==len(dll),name
print('PASS: complete payload manifest and unsigned UE4SS.dll and dwmapi.dll')
# A truncated footer must not be accepted as a valid installer.
try: build.unpack(exe.read_bytes()[:-1])
except (AssertionError,ValueError): pass
else: raise AssertionError('truncated installer accepted')
for p in [archive,exe]: print(hashlib.sha256(p.read_bytes()).hexdigest()+'  '+p.name)
print(f'PASS: {len(expected)} production files match source in ZIP and EXE; root INSTALL.txt present; EXE separate; ZIP has only CurseForge-allowed extensions')
