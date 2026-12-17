"""Idempotently configures Taraz Android Gradle flavors (direct & playstore) and SDK levels."""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
APP_DIR = os.path.join(ROOT, "android", "app")
KTS_PATH = os.path.join(APP_DIR, "build.gradle.kts")
GROOVY_PATH = os.path.join(APP_DIR, "build.gradle")

KTS_FLAVOR_BLOCK = """
    flavorDimensions += "distribution"
    productFlavors {
        create("direct") {
            dimension = "distribution"
            applicationIdSuffix = ".direct"
            versionNameSuffix = "-direct"
        }
        create("playstore") {
            dimension = "distribution"
        }
    }
"""

GROOVY_FLAVOR_BLOCK = """
    flavorDimensions "distribution"
    productFlavors {
        direct {
            dimension "distribution"
            applicationIdSuffix ".direct"
            versionNameSuffix "-direct"
        }
        playstore {
            dimension "distribution"
        }
    }
"""


def patch_kts(text: str) -> str:
    text = re.sub(r"compileSdk\s*=\s*[^\r\n]+", "compileSdk = maxOf(flutter.compileSdkVersion, 35)", text)
    text = re.sub(r"minSdk\s*=\s*[^\r\n]+", "minSdk = maxOf(flutter.minSdkVersion, 24)", text)
    text = re.sub(r"targetSdk\s*=\s*[^\r\n]+", "targetSdk = maxOf(flutter.targetSdkVersion, 35)", text)

    if 'flavorDimensions += "distribution"' not in text:
        anchor = "defaultConfig {"
        idx = text.find(anchor)
        if idx == -1:
            raise RuntimeError("Could not find defaultConfig block in build.gradle.kts")
        # Insert after defaultConfig { ... }
        depth = 0
        pos = idx
        while pos < len(text):
            if text[pos] == "{":
                depth += 1
            elif text[pos] == "}":
                depth -= 1
                if depth == 0:
                    text = text[: pos + 1] + "\n" + KTS_FLAVOR_BLOCK + text[pos + 1 :]
                    break
            pos += 1

    if "proguard-rules.pro" not in text:
        if "release {" in text:
            text = text.replace(
                "release {",
                'release {\n            proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")',
                1,
            )

    if "androidx.core:core-ktx" not in text:
        if "dependencies {" in text:
            text = text.replace(
                "dependencies {",
                'dependencies {\n    implementation("androidx.core:core-ktx:1.13.1")',
                1,
            )
        else:
            text += '\ndependencies {\n    implementation("androidx.core:core-ktx:1.13.1")\n}\n'

    return text


def patch_groovy(text: str) -> str:
    text = re.sub(r"compileSdk(?:Version)?\s+[^\r\n]+", "compileSdk = Math.max(flutter.compileSdkVersion, 35)", text)
    text = re.sub(r"minSdk(?:Version)?\s+[^\r\n]+", "minSdk = Math.max(flutter.minSdkVersion, 24)", text)
    text = re.sub(r"targetSdk(?:Version)?\s+[^\r\n]+", "targetSdk = Math.max(flutter.targetSdkVersion, 35)", text)

    if 'flavorDimensions "distribution"' not in text:
        anchor = "defaultConfig {"
        idx = text.find(anchor)
        if idx == -1:
            raise RuntimeError("Could not find defaultConfig block in build.gradle")
        depth = 0
        pos = idx
        while pos < len(text):
            if text[pos] == "{":
                depth += 1
            elif text[pos] == "}":
                depth -= 1
                if depth == 0:
                    text = text[: pos + 1] + "\n" + GROOVY_FLAVOR_BLOCK + text[pos + 1 :]
                    break
            pos += 1

    if "proguard-rules.pro" not in text and "release {" in text:
        text = text.replace(
            "release {",
            "release {\n            proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'",
            1,
        )

    if "androidx.core:core-ktx" not in text:
        if "dependencies {" in text:
            text = text.replace(
                "dependencies {",
                "dependencies {\n    implementation 'androidx.core:core-ktx:1.13.1'",
                1,
            )
        else:
            text += "\ndependencies {\n    implementation 'androidx.core:core-ktx:1.13.1'\n}\n"

    return text


def main() -> None:
    if os.path.exists(KTS_PATH):
        with open(KTS_PATH, "r", encoding="utf-8") as f:
            orig = f.read()
        updated = patch_kts(orig)
        with open(KTS_PATH, "w", encoding="utf-8") as f:
            f.write(updated)
        print("Patched android/app/build.gradle.kts successfully.")
    elif os.path.exists(GROOVY_PATH):
        with open(GROOVY_PATH, "r", encoding="utf-8") as f:
            orig = f.read()
        updated = patch_groovy(orig)
        with open(GROOVY_PATH, "w", encoding="utf-8") as f:
            f.write(updated)
        print("Patched android/app/build.gradle successfully.")
    else:
        print("ERROR: Neither build.gradle.kts nor build.gradle found.", file=sys.stderr)
        sys.exit(1)


if __name__ == "__main__":
    main()
