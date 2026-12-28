#!/usr/bin/env python3
"""Apply the E.ROBOT application ID, Firebase plugin, and release signing setup."""

from __future__ import annotations

import re
import os
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
ANDROID = ROOT / "android"
PACKAGE_ID = "com.erobot.ai"


def insert_plugin(path: Path, plugin: str) -> None:
    source = path.read_text(encoding="utf-8")
    if "com.google.gms.google-services" in source:
        return
    pattern = re.compile(r"plugins\s*\{")
    match = pattern.search(source)
    if not match:
        raise RuntimeError(f"No plugins block found in {path}.")
    kotlin = path.suffix == ".kts"
    line = (
        '    id("com.google.gms.google-services") version "4.4.2" apply false\n'
        if plugin == "settings" and kotlin
        else '    id "com.google.gms.google-services" version "4.4.2" apply false\n'
        if plugin == "settings"
        else '    id("com.google.gms.google-services")\n'
        if kotlin
        else '    id "com.google.gms.google-services"\n'
    )
    index = match.end()
    source = source[:index] + "\n" + line + source[index:]
    path.write_text(source, encoding="utf-8")


def configure_kotlin(build_file: Path) -> None:
    source = build_file.read_text(encoding="utf-8")
    for field in ("namespace", "applicationId"):
        source, count = re.subn(
            rf'({field}\s*=\s*)["\'][^"\']+["\']',
            rf'\1"{PACKAGE_ID}"',
            source,
            count=1,
        )
        if count != 1:
            raise RuntimeError(f"Could not configure {field} in {build_file}.")

    debug_signing = 'signingConfig = signingConfigs.getByName("debug")'
    if debug_signing not in source:
        raise RuntimeError(f"Release signing block not found in {build_file}.")
    source = source.replace(
        "    buildTypes {",
        """    signingConfigs {
        create("release") {
            storeFile = file(
                System.getenv("ANDROID_KEYSTORE_FILE")
                    ?: "${System.getProperty("user.home")}/.android/debug.keystore"
            )
            storePassword = System.getenv("ANDROID_KEYSTORE_PASSWORD") ?: "android"
            keyAlias = System.getenv("ANDROID_KEY_ALIAS") ?: "androiddebugkey"
            keyPassword = System.getenv("ANDROID_KEY_PASSWORD") ?: "android"
        }
    }

    buildTypes {""",
        1,
    )
    source = source.replace(
        debug_signing,
        'signingConfig = signingConfigs.getByName("release")',
        1,
    )
    build_file.write_text(source, encoding="utf-8")


def configure_groovy(build_file: Path) -> None:
    source = build_file.read_text(encoding="utf-8")
    for field in ("namespace", "applicationId"):
        source, count = re.subn(
            rf'({field}\s*=?\s*)["\'][^"\']+["\']',
            rf'\1"{PACKAGE_ID}"',
            source,
            count=1,
        )
        if count != 1:
            raise RuntimeError(f"Could not configure {field} in {build_file}.")

    debug_forms = (
        "signingConfig = signingConfigs.debug",
        "signingConfig signingConfigs.debug",
    )
    matched = next((form for form in debug_forms if form in source), None)
    if matched is None:
        raise RuntimeError(f"Release signing block not found in {build_file}.")
    source = source.replace(
        "    buildTypes {",
        """    signingConfigs {
        release {
            storeFile file(System.getenv("ANDROID_KEYSTORE_FILE") ?: System.getProperty("user.home") + "/.android/debug.keystore")
            storePassword System.getenv("ANDROID_KEYSTORE_PASSWORD") ?: "android"
            keyAlias System.getenv("ANDROID_KEY_ALIAS") ?: "androiddebugkey"
            keyPassword System.getenv("ANDROID_KEY_PASSWORD") ?: "android"
        }
    }

    buildTypes {""",
        1,
    )
    source = source.replace(matched, "signingConfig signingConfigs.release", 1)
    build_file.write_text(source, encoding="utf-8")


def main() -> None:
    settings = next(
        (path for path in (ANDROID / "settings.gradle.kts", ANDROID / "settings.gradle") if path.exists()),
        None,
    )
    app_build = next(
        (path for path in (ANDROID / "app/build.gradle.kts", ANDROID / "app/build.gradle") if path.exists()),
        None,
    )
    activity = next(ANDROID.glob("app/src/main/kotlin/**/MainActivity.kt"), None)
    manifest = ANDROID / "app/src/main/AndroidManifest.xml"
    if not all((settings, app_build, activity, manifest.exists())):
        raise RuntimeError("Run `flutter create --platforms android` before configuring Android.")

    if os.environ.get("EROBOT_CONFIGURE_FIREBASE", "1") != "0":
        insert_plugin(settings, "settings")
        insert_plugin(app_build, "app")
    if app_build.suffix == ".kts":
        configure_kotlin(app_build)
    else:
        configure_groovy(app_build)

    activity_source = activity.read_text(encoding="utf-8")
    activity_source, count = re.subn(
        r"^package\s+[\w.]+",
        f"package {PACKAGE_ID}",
        activity_source,
        count=1,
        flags=re.MULTILINE,
    )
    if count != 1:
        raise RuntimeError(f"Could not configure the package in {activity}.")
    activity_root = ANDROID / "app/src/main/kotlin"
    activity_target = activity_root.joinpath(*PACKAGE_ID.split("."), activity.name)
    activity_target.parent.mkdir(parents=True, exist_ok=True)
    activity_target.write_text(activity_source, encoding="utf-8")
    if activity_target != activity:
        activity.unlink()

    manifest_source = manifest.read_text(encoding="utf-8")
    manifest_source, count = re.subn(
        r'android:label="[^"]+"',
        'android:label="E.ROBOT AI PRO"',
        manifest_source,
        count=1,
    )
    if count != 1:
        raise RuntimeError(f"Could not configure the launcher label in {manifest}.")
    manifest.write_text(manifest_source, encoding="utf-8")

    logo = ROOT / "assets/logo_dark.png"
    resources = ANDROID / "app/src/main/res"
    for launcher_icon in resources.glob("mipmap-*/ic_launcher.png"):
        launcher_icon.write_bytes(logo.read_bytes())
    for round_icon in resources.glob("mipmap-*/ic_launcher_round.png"):
        round_icon.write_bytes(logo.read_bytes())


if __name__ == "__main__":
    try:
        main()
    except (OSError, RuntimeError) as error:
        print(f"Android configuration failed: {error}", file=sys.stderr)
        raise SystemExit(1) from error
