"""Structural checks for the hand-written Xcode project, runnable on Linux."""
import pathlib
import plistlib
import sys

from pbxproj import XcodeProject

root = pathlib.Path(__file__).resolve().parent.parent
p = XcodeProject.load(str(root / "Cars3D.xcodeproj" / "project.pbxproj"))
target = p.get_target_by_name("Cars3D")
print("target:", target.name, target.productType)
assert target.productType == "com.apple.product-type.application"

missing = []
for phase_id in target.buildPhases:
    phase = p.objects[phase_id]
    print("phase:", phase.isa)
    for build_file_id in getattr(phase, "files", []):
        build_file = p.objects[build_file_id]
        ref = p.objects[build_file.fileRef]
        name = getattr(ref, "path", None)
        if not name or name.endswith(".app"):
            continue
        found = list(root.glob("**/" + name))
        print("   ", name, "->", found[0].relative_to(root) if found else "MISSING")
        if not found:
            missing.append(name)

assert not missing, f"missing files: {missing}"

for config_id in p.objects[target.buildConfigurationList].buildConfigurations:
    config = p.objects[config_id]
    settings = config.buildSettings
    print(
        "config", config.name,
        "| bundle", settings["PRODUCT_BUNDLE_IDENTIFIER"],
        "| info plist", settings["INFOPLIST_FILE"],
        "| generate plist", settings["GENERATE_INFOPLIST_FILE"],
        "| icon set", settings["ASSETCATALOG_COMPILER_APPICON_NAME"],
    )
    assert settings["GENERATE_INFOPLIST_FILE"] == "NO"
    assert settings["INFOPLIST_FILE"] == "Info.plist"

for config in p.objects.get_project_configurations():
    print("project config", config.name, "| deployment target",
          config.buildSettings["IPHONEOS_DEPLOYMENT_TARGET"])
    assert config.buildSettings["IPHONEOS_DEPLOYMENT_TARGET"] == "15.0"

info = plistlib.loads((root / "Info.plist").read_bytes())
print("display name:", info["CFBundleDisplayName"])
print("orientations:", info["UISupportedInterfaceOrientations"])
assert info["CFBundleDisplayName"] == "\u0633\u0628\u0627\u0642 \u0627\u0644\u0633\u064a\u0627\u0631\u0627\u062a"
assert "UIInterfaceOrientationLandscapeLeft" in info["UISupportedInterfaceOrientations"]
assert "UIInterfaceOrientationPortrait" in info["UISupportedInterfaceOrientations"]
assert info["UIRequiresFullScreen"] is True

# iOS 27 SDK apps must adopt the scene life cycle or they fail to launch (black screen).
scene = info["UIApplicationSceneManifest"]
configs = scene["UISceneConfigurations"]["UIWindowSceneSessionRoleApplication"]
assert configs[0]["UISceneDelegateClassName"].endswith("SceneDelegate")
print("scene delegate:", configs[0]["UISceneDelegateClassName"])
assert (root / "Sources" / "SceneDelegate.swift").exists()

icon = root / "Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png"
assert icon.read_bytes()[:8] == b"\x89PNG\r\n\x1a\n", "app icon is not a PNG"
print("app icon:", icon.stat().st_size, "bytes")
print("PROJECT OK")
