import sys, zipfile, plistlib, subprocess, os
p = sys.argv[1]
z = zipfile.ZipFile(p)
names = z.namelist()
print("entries:", len(names))
tops = sorted({n.split('/')[0] for n in names})
print("top level:", tops)
appdirs = sorted({n.split('/')[1] for n in names if n.startswith('Payload/') and len(n.split('/')) > 2})
print("payload app:", appdirs)
info = [n for n in names if n.count('/') == 2 and n.endswith('.app/Info.plist')]
print("info plist:", info)
if info:
    raw = z.read(info[0])
    d = plistlib.loads(raw)
    for k in ("CFBundleIdentifier","CFBundleExecutable","CFBundleName","CFBundleDisplayName","MinimumOSVersion",
              "UISupportedInterfaceOrientations","UISupportedInterfaceOrientations~ipad","UIRequiresFullScreen",
              "UIStatusBarHidden","CFBundleShortVersionString","CFBundleVersion","UIDeviceFamily","DTPlatformName","DTSDKName"):
        print(" ", k, "=", d.get(k))
exe = [n for n in names if n.count('/') == 2 and n.endswith('.app/Cars3D')]
print("exe:", exe)
if exe:
    z.extract(exe[0], "/tmp/ipa-x")
    path = os.path.join("/tmp/ipa-x", exe[0])
    print(subprocess.run(["file", path], capture_output=True, text=True).stdout.strip())
    print("size:", os.path.getsize(path))
print("total ipa size:", os.path.getsize(p))
