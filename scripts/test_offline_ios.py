#!/usr/bin/env python3
"""Build-product guard for HealthMore's no-app-network policy (iOS)."""
import pathlib, subprocess, sys, re, plistlib

def run(*cmd):
    return subprocess.check_output(cmd, text=True, stderr=subprocess.STDOUT)

if len(sys.argv) != 2:
    raise SystemExit("Usage: python3 test_offline_ios.py /path/to/HealthMore.app")
app = pathlib.Path(sys.argv[1])
bundles = [app, *app.glob("PlugIns/*.appex")]
assert len(bundles) >= 2, "Missing embedded widget"
pattern = re.compile(r'URLSession|CFNetwork|WKWebView|NWConnection|NWPathMonitor|\bnw_(?:connection|path|browser|listener|resolver)|(?:^|\s)_(?:socket|connect|connectx|getaddrinfo|gethostbyname|sendto|sendmsg|SCNetworkReachability\w*)\b|NSPersistentCloudKitContainer|CKContainer|Aptabase|AppStats', re.I | re.M)
for bundle in bundles:
    with (bundle / 'Info.plist').open('rb') as f:
        info = plistlib.load(f)
    assert not info.get('NSLocalNetworkUsageDescription'), bundle
    assert not info.get('NSBonjourServices'), bundle
    for mode in info.get('UIBackgroundModes', []):
        assert mode not in ('fetch', 'remote-notification'), (bundle, mode)
    exe = bundle / info['CFBundleExecutable']
    binaries = [exe, *bundle.glob('*.dylib'), *bundle.glob('Frameworks/*.framework/*')]
    seen = set()
    for binary in binaries:
        if not binary.is_file() or binary in seen: continue
        seen.add(binary)
        if 'Mach-O' not in run('file', '-b', str(binary)): continue
        imports = run('nm', '-u', str(binary))
        assert not pattern.search(imports), f"Prohibited network import in {binary}: {pattern.search(imports).group(0)}"
        print(f"PASS {binary.relative_to(app)}")
    # SwiftData CloudKitDatabase.none is intentionally allowed; no sync capabilities.
    entitlements = subprocess.run(['codesign','-d','--entitlements','-','--xml',str(bundle)],stdout=subprocess.PIPE,stderr=subprocess.DEVNULL, check=False).stdout
    if entitlements.strip():
        parsed=plistlib.loads(entitlements)
        assert not parsed.get('com.apple.developer.icloud-container-identifiers')
        assert not parsed.get('com.apple.developer.icloud-services')
        assert not parsed.get('aps-environment')
print('PASS: compiled app + widget have no direct network API imports or cloud/push/LAN capability')
