"""Verify direct vs playstore merged AndroidManifest SMS permissions."""
import os
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DIRECT_MANIFEST = os.path.join(
    ROOT, "build", "app", "intermediates", "merged_manifest", "directRelease", "processDirectReleaseMainManifest", "AndroidManifest.xml"
)
PLAY_MANIFEST = os.path.join(
    ROOT, "build", "app", "intermediates", "merged_manifest", "playstoreRelease", "processPlaystoreReleaseMainManifest", "AndroidManifest.xml"
)


def find_manifest(flavor_dir: str) -> str:
    base = os.path.join(ROOT, "build", "app", "intermediates", "merged_manifest", flavor_dir)
    for root, _, files in os.walk(base):
        if "AndroidManifest.xml" in files:
            return os.path.join(root, "AndroidManifest.xml")
    raise FileNotFoundError(f"Merged manifest not found under {base}")


def main() -> None:
    direct_path = DIRECT_MANIFEST if os.path.exists(DIRECT_MANIFEST) else find_manifest("directRelease")
    play_path = PLAY_MANIFEST if os.path.exists(PLAY_MANIFEST) else find_manifest("playstoreRelease")

    with open(direct_path, "r", encoding="utf-8") as f:
        direct_xml = f.read()
    with open(play_path, "r", encoding="utf-8") as f:
        play_xml = f.read()

    if "android.permission.RECEIVE_SMS" not in direct_xml or "android.permission.READ_SMS" not in direct_xml:
        print("ERROR: directRelease manifest is missing RECEIVE_SMS or READ_SMS!", file=sys.stderr)
        sys.exit(1)

    if "READ_SMS" in play_xml or "RECEIVE_SMS" in play_xml or "DirectSmsReceiver" in play_xml:
        print("ERROR: playstoreRelease manifest MUST NOT contain READ_SMS, RECEIVE_SMS, or DirectSmsReceiver!", file=sys.stderr)
        sys.exit(1)

    print("OK: directRelease includes SMS permissions; playstoreRelease is 100% clean of SMS permissions.")


if __name__ == "__main__":
    main()
