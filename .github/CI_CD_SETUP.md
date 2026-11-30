# MarkTo release setup

## Pull-request checks

[macOS Checks](workflows/macos-checks.yml) runs on pull requests and pushes to `main`. It runs [the local validation script](../scripts/check-macos.sh) without signing credentials.

## Developer ID distribution

The [release workflow](workflows/release.yml) runs on pushes to `release` or by manual dispatch on that branch. It validates the exact commit, signs the universal app, notarizes and staples it, verifies Gatekeeper acceptance, and publishes a DMG and SHA-256 checksum. It reads the version and build from the archived app and requires the release tag to refer to the commit used for the build.

The signing job uses the `production` environment. If it requires deployment approval, the designated reviewer approves that job. Configure these secrets for the workflow. GitHub also resolves repository-level secrets when the environment has no matching value.

| Secret | Value |
| --- | --- |
| `DEVELOPER_ID_APPLICATION_P12` | Base64-encoded PKCS#12 export of the Developer ID Application identity and private key |
| `CERT_PASSWORD` | Password used for that export |
| `APPLE_ID` | Apple Developer account used for notarization |
| `APPLE_ID_PASSWORD` | App-specific password for notarization |
| `TEAM_ID` | Apple Developer team ID for the certificate |

Export the identity through Keychain Access and keep the certificate, private key, and passwords outside the repository. The workflow signs an app inside a DMG using the Developer ID Application identity. The temporary signing keychain belongs to the workflow run.

Update [Version.xcconfig](../MarkTo/Version.xcconfig) and the [changelog](../CHANGELOG.md) before promoting the reviewed commit. If a publish attempt leaves a draft, inspect the draft and its assets before retrying. The workflow refuses to replace an existing release or draft, or to publish over a tag pointing to a different commit.

## Mac App Store distribution

Use the sandboxed `MarkTo-AppStore` scheme and the [Mac App Store submission guide](../docs/APP_STORE_SUBMISSION_GUIDE.md).
