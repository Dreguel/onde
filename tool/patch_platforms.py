#!/usr/bin/env python3
"""Adapte les dossiers android/ et ios/ générés par `flutter create`.

- Android : Internet, flux http autorisés, Android TV / Fire TV (leanback, banner,
  pas d'écran tactile requis), nom ONDE, icône, signature fixe si une clé est fournie.
- iOS : flux http autorisés, nom ONDE, icône, lecture audio en arrière-plan.
"""
import json
import os
import re
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ICON = os.path.join(ROOT, "assets", "icon.png")
BANNER = os.path.join(ROOT, "assets", "banner.png")


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def write(p, s):
    with open(p, "w", encoding="utf-8") as f:
        f.write(s)


def patch_android():
    if not os.path.isdir(os.path.join(ROOT, "android")):
        return
    main = os.path.join(ROOT, "android", "app", "src", "main")
    manifest_p = os.path.join(main, "AndroidManifest.xml")
    m = read(manifest_p)

    perms = (
        '    <uses-permission android:name="android.permission.INTERNET"/>\n'
        '    <uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>\n'
        '    <uses-permission android:name="android.permission.WAKE_LOCK"/>\n'
        '    <uses-feature android:name="android.software.leanback" android:required="false"/>\n'
        '    <uses-feature android:name="android.hardware.touchscreen" android:required="false"/>\n'
    )
    if "android.permission.INTERNET" not in m:
        m = re.sub(r"(<manifest[^>]*>\s*\n)", lambda x: x.group(1) + perms, m, count=1)

    def app_attrs(match):
        tag = match.group(0)
        tag = re.sub(r'android:label="[^"]*"', 'android:label="ONDE"', tag)
        for attr in ('android:usesCleartextTraffic="true"', 'android:banner="@drawable/banner"'):
            name = attr.split("=")[0]
            if name not in tag:
                tag = tag.replace("<application", "<application\n        " + attr, 1)
        return tag

    m = re.sub(r"<application[^>]*>", app_attrs, m, count=1, flags=re.S)

    if "LEANBACK_LAUNCHER" not in m:
        m = m.replace(
            '<category android:name="android.intent.category.LAUNCHER"/>',
            '<category android:name="android.intent.category.LAUNCHER"/>\n'
            '                <category android:name="android.intent.category.LEANBACK_LAUNCHER"/>',
            1,
        )
    # Le lecteur gère lui-même l'orientation ; on évite que l'activité redémarre
    write(manifest_p, m)
    print("AndroidManifest.xml OK")

    # Banner Android TV
    drawable = os.path.join(main, "res", "drawable")
    os.makedirs(drawable, exist_ok=True)
    Image.open(BANNER).convert("RGBA").resize((320, 180), Image.LANCZOS).save(os.path.join(drawable, "banner.png"))

    # Icônes
    sizes = {"mdpi": 48, "hdpi": 72, "xhdpi": 96, "xxhdpi": 144, "xxxhdpi": 192}
    src = Image.open(ICON).convert("RGBA")
    for dens, px in sizes.items():
        d = os.path.join(main, "res", f"mipmap-{dens}")
        os.makedirs(d, exist_ok=True)
        src.resize((px, px), Image.LANCZOS).save(os.path.join(d, "ic_launcher.png"))
    print("Icônes Android OK")

    # Signature : seulement si une clé est fournie par les secrets GitHub
    # (ONDE_KEYSTORE_PATH / ONDE_KEYSTORE_PASSWORD). Sinon, clé de debug.
    if not os.environ.get("ONDE_KEYSTORE_PATH"):
        print("Pas de clé de signature fournie : signature debug")
        return
    app_dir = os.path.join(ROOT, "android", "app")
    kts = os.path.join(app_dir, "build.gradle.kts")
    groovy = os.path.join(app_dir, "build.gradle")
    if os.path.exists(kts):
        g = read(kts)
        block = (
            "    signingConfigs {\n"
            '        create("release") {\n'
            '            storeFile = file(System.getenv("ONDE_KEYSTORE_PATH"))\n'
            '            storePassword = System.getenv("ONDE_KEYSTORE_PASSWORD")\n'
            '            keyAlias = System.getenv("ONDE_KEY_ALIAS") ?: "onde"\n'
            '            keyPassword = System.getenv("ONDE_KEYSTORE_PASSWORD")\n'
            "        }\n"
            "    }\n"
        )
        if 'create("release")' not in g:
            g = re.sub(r"(android\s*\{\s*\n)", lambda x: x.group(1) + block, g, count=1)
        g = g.replace('signingConfig = signingConfigs.getByName("debug")', 'signingConfig = signingConfigs.getByName("release")')
        write(kts, g)
    elif os.path.exists(groovy):
        g = read(groovy)
        block = (
            "    signingConfigs {\n"
            "        release {\n"
            "            storeFile file(System.getenv('ONDE_KEYSTORE_PATH'))\n"
            "            storePassword System.getenv('ONDE_KEYSTORE_PASSWORD')\n"
            "            keyAlias System.getenv('ONDE_KEY_ALIAS') ?: 'onde'\n"
            "            keyPassword System.getenv('ONDE_KEYSTORE_PASSWORD')\n"
            "        }\n"
            "    }\n"
        )
        if "signingConfigs {" not in g:
            g = re.sub(r"(android\s*\{\s*\n)", lambda x: x.group(1) + block, g, count=1)
        g = g.replace("signingConfig signingConfigs.debug", "signingConfig signingConfigs.release")
        write(groovy, g)
    print("Signature Android OK")


def patch_ios():
    ios = os.path.join(ROOT, "ios")
    if not os.path.isdir(ios):
        return
    plist_p = os.path.join(ios, "Runner", "Info.plist")
    p = read(plist_p)
    extra = (
        "\t<key>NSAppTransportSecurity</key>\n\t<dict>\n\t\t<key>NSAllowsArbitraryLoads</key>\n\t\t<true/>\n"
        "\t\t<key>NSAllowsArbitraryLoadsForMedia</key>\n\t\t<true/>\n\t</dict>\n"
        "\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>audio</string>\n\t</array>\n"
    )
    if "NSAppTransportSecurity" not in p:
        p = p.replace("<dict>\n", "<dict>\n" + extra, 1)
    p = re.sub(r"(<key>CFBundleDisplayName</key>\s*<string>)[^<]*(</string>)", r"\1ONDE\2", p)
    write(plist_p, p)
    print("Info.plist OK")

    icons = os.path.join(ios, "Runner", "Assets.xcassets", "AppIcon.appiconset")
    contents_p = os.path.join(icons, "Contents.json")
    if os.path.exists(contents_p):
        src = Image.open(ICON).convert("RGB")  # iOS refuse la transparence
        for img in json.loads(read(contents_p)).get("images", []):
            fn = img.get("filename")
            if not fn:
                continue
            size = float(img["size"].split("x")[0])
            scale = float(img.get("scale", "1x").rstrip("x"))
            px = int(round(size * scale))
            src.resize((px, px), Image.LANCZOS).save(os.path.join(icons, fn))
        print("Icônes iOS OK")


if __name__ == "__main__":
    patch_android()
    patch_ios()
