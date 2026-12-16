#!/usr/bin/env python3
"""Append the shared BetterSpellWheel production payload and clean UE4SS to the Windows stub.
Usage: build.py stub.exe ue4ss-directory dwmapi.dll UE4SS-LICENSE.txt output.exe
"""
from pathlib import Path
import hashlib
import struct
import sys
import json
import os
import re
import shutil
import subprocess
import tempfile
sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
from release_manifest import version, production_files

# Keep the header checks and signing profile in sync with Together c2da7eb6.
def payload_len(blob):
    """installer/rsence-sig.h's rs_payload_len: for a PE image whose Authenticode certificate table (security data
    directory, a file offset) runs to the end of the file, where that table starts; else len(blob)."""
    n = len(blob)
    if n < 0x40 or blob[:2] != b'MZ':
        return n
    pe = struct.unpack_from('<I', blob, 0x3c)[0]
    if pe > n or n - pe < 24 or blob[pe:pe + 4] != b'PE\0\0':
        return n
    opt, opt_size = pe + 24, struct.unpack_from('<H', blob, pe + 20)[0]
    if n - opt < opt_size or opt_size < 2:
        return n
    dirs = {0x20b: 112, 0x10b: 96}.get(struct.unpack_from('<H', blob, opt)[0])
    if not dirs or opt_size < dirs + 5 * 8 or struct.unpack_from('<I', blob, opt + dirs - 4)[0] < 5:
        return n
    at, size = struct.unpack_from('<II', blob, opt + dirs + 4 * 8)
    return at if at and size and at <= n and size == n - at else n


SIGN_ENDPOINT = 'https://eus.codesigning.azure.net/'
SIGN_ACCOUNT = 'restartlabs-signing'
SIGN_PROFILE = 'cuttlecode'
# Artifact Signing certificates live ~3 days: without the RFC 3161 timestamp a signature goes invalid almost at once
SIGN_TIMESTAMP = 'http://timestamp.acs.microsoft.com'
SIGN_PUBLISHER = 'Restart Labs LLC'
SIGN_ENV = ('AZURE_TENANT_ID', 'AZURE_CLIENT_ID', 'AZURE_CLIENT_SECRET')   # the cuttle-release-signing app
# the dlib authenticates through DefaultAzureCredential: only the service principal in SIGN_ENV, never a cached login
SIGN_EXCLUDE = ['ManagedIdentityCredential', 'WorkloadIdentityCredential', 'SharedTokenCacheCredential',
                'VisualStudioCredential', 'VisualStudioCodeCredential', 'AzureCliCredential', 'AzurePowerShellCredential',
                'AzureDeveloperCliCredential', 'InteractiveBrowserCredential']


def signtool():
    tool = os.environ.get('SIGNTOOL') or shutil.which('signtool')
    if not tool:   # the newest Windows SDK's x64 signtool
        kits = sorted(Path(r'C:\Program Files (x86)\Windows Kits\10\bin').glob('10.*/x64/signtool.exe'))
        tool = str(kits[-1]) if kits else None
    if not tool or not Path(tool).is_file():
        raise SystemExit('signing: signtool.exe not found (install the Windows SDK, put it on PATH or set SIGNTOOL)')
    return tool


def signing_dlib():
    dlib = os.environ.get('ARTIFACT_SIGNING_DLIB')
    if not dlib:
        found = sorted(Path(os.environ.get('LOCALAPPDATA', '.')).glob('ArtifactSigning/*/bin/x64/Azure.CodeSigning.Dlib.dll'))
        dlib = str(found[-1]) if found else None
    if not dlib or not Path(dlib).is_file():
        raise SystemExit('signing: set ARTIFACT_SIGNING_DLIB to the x64 Azure.CodeSigning.Dlib.dll '
                         '(NuGet Microsoft.ArtifactSigning.Client, bin/x64; installer/README.md "Signing")')
    return dlib


def verify_signed(path):
    """signtool verify /pa: a valid chain, our publisher and a timestamp. Returns signtool's report."""
    r = subprocess.run([signtool(), 'verify', '/pa', '/v', str(path)], capture_output=True, text=True)
    report = r.stdout + r.stderr
    if r.returncode or 'Successfully verified' not in report:
        raise SystemExit(f'signtool verify /pa failed for {path}:\n{report}')
    signer = report.split('Signing Certificate Chain:', 1)[-1].split('The signature is timestamped', 1)[0]
    issued = re.findall(r'Issued to: (.+)', signer)
    if not issued or issued[-1].strip() != SIGN_PUBLISHER:   # the leaf is the last certificate of the signing chain
        raise SystemExit(f'{path} is signed by {issued[-1].strip() if issued else "?"}, not {SIGN_PUBLISHER}')
    if 'The signature is timestamped' not in report:
        raise SystemExit(f'{path} has no timestamp: it would stop verifying when the ~3-day certificate expires')
    return report


def sign(path):
    if sys.platform != 'win32' or os.environ.get('RSENCE_SIGN') != '1':
        raise SystemExit('Run on Windows with RSENCE_SIGN=1')
    if not all(os.environ.get(key) for key in SIGN_ENV):
        raise SystemExit('Azure signing credentials are incomplete')
    meta = {'Endpoint': SIGN_ENDPOINT, 'CodeSigningAccountName': SIGN_ACCOUNT, 'CertificateProfileName': SIGN_PROFILE,
            'ExcludeCredentials': SIGN_EXCLUDE}
    with tempfile.TemporaryDirectory() as d:
        mf = Path(d) / 'metadata.json'
        mf.write_text(json.dumps(meta))
        r = subprocess.run([signtool(), 'sign', '/v', '/fd', 'SHA256', '/tr', SIGN_TIMESTAMP, '/td', 'SHA256',
                            '/dlib', signing_dlib(), '/dmdf', str(mf), str(path)], capture_output=True, text=True)
    if r.returncode:
        raise SystemExit(f'Azure Artifact Signing failed (status {r.returncode})')
    verify_signed(path)


def unpack(blob):
    blob = blob[:payload_len(blob)]
    assert blob[-8:] == b'BSWPAY01', 'invalid payload marker'
    pos = struct.unpack_from('<Q', blob, len(blob)-16)[0]
    end = len(blob)-16
    result = {}
    while pos < end:
        n = struct.unpack_from('<I', blob, pos)[0]; pos += 4
        assert 0 < n < 260 and pos+n+8 <= end
        name = blob[pos:pos+n].decode('utf-8'); pos += n
        size = struct.unpack_from('<Q', blob, pos)[0]; pos += 8
        assert pos+size <= end and name not in result
        assert not name.startswith('/') and not any(c in name for c in ('..', '\\', ':', '\0'))
        result[name] = blob[pos:pos+size]; pos += size
    assert pos == end
    return result

def main():
    stub, ue4ss, dwmapi, license_file, out = map(Path, sys.argv[1:6])
    files = {'VERSION': version().encode(), 'dwmapi.dll': dwmapi.read_bytes(),
             'UE4SS.dll': (ue4ss/'UE4SS.dll').read_bytes(),
             'UE4SS-settings.ini': (ue4ss/'UE4SS-settings.ini').read_bytes(),
             'UE4SS-LICENSE.txt': license_file.read_bytes(), **production_files()}
    assert len(files) < 256
    data = bytearray(stub.read_bytes())
    assert data[:2] == b'MZ', 'Windows executable required'
    assert payload_len(data) == len(data), 'sign the finished installer, not the stub'
    entries = bytearray()
    for name, body in files.items():
        n = name.encode(); entries += struct.pack('<I', len(n)) + n + struct.pack('<Q', len(body)) + body
    # Keep the footer immediately before the 8-byte aligned certificate table.
    data += bytes(-(len(data) + len(entries) + 16) % 8)
    offset = len(data)
    data += entries + struct.pack('<Q', offset) + b'BSWPAY01'
    assert unpack(data) == files
    out.parent.mkdir(parents=True, exist_ok=True)
    # Publish the file only after signing and verifying all payload bytes.
    with tempfile.TemporaryDirectory(dir=out.parent) as tmp:
        candidate = Path(tmp) / out.name
        candidate.write_bytes(data)
        sign(candidate)
        signed = candidate.read_bytes()
        assert payload_len(signed) == len(data) < len(signed)
        assert unpack(signed) == files
        candidate.replace(out)
    manifest = {name: hashlib.sha256(body).hexdigest() for name, body in files.items()}
    out.with_suffix('.manifest.json').write_text(json.dumps(manifest, indent=2)+'\n')
    print(f'{out}: {version()}, {len(files)} entries, {len(signed):,} bytes; payload hashes verified')

if __name__ == '__main__': main()
