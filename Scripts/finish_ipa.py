"""Дописывает в неподписанный .ipa ключи, которые Xcode опускает: версию, номер сборки и язык.

Xcode с GENERATE_INFOPLIST_FILE берёт версию только из MARKETING_VERSION и CURRENT_PROJECT_VERSION.
В project.yml их нет, поэтому значения из Resources/Info.plist в сборку не доходят.
Запуск: python3 finish_ipa.py путь/к/DuneLift.ipa
"""
import os, pathlib, plistlib, sys, zipfile

KEYS = ("CFBundleShortVersionString", "CFBundleVersion", "CFBundleDevelopmentRegion")
PLIST = "Payload/DuneLift.app/Info.plist"
source = plistlib.loads((pathlib.Path(__file__).resolve().parent.parent / "Resources" / "Info.plist").read_bytes())
ipa = pathlib.Path(sys.argv[1])
tmp = ipa.with_suffix(".tmp")
with zipfile.ZipFile(ipa) as old, zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as new:
    for item in old.infolist():
        data = old.read(item)
        if item.filename == PLIST:
            info = plistlib.loads(data)
            info.update({k: source[k] for k in KEYS})
            data = plistlib.dumps(info, fmt=plistlib.FMT_BINARY)
        new.writestr(item, data)     # права на файлы сохраняются вместе с записью
os.replace(tmp, ipa)
print(ipa.name, *(f"{k}={source[k]}" for k in KEYS))
