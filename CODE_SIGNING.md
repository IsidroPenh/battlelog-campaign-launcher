# Code signing policy

Releases are **not code-signed** at the moment, so Windows SmartScreen shows an *unknown publisher* warning (**More info > Run anyway**).

> **Status:** the project applied to the [SignPath Foundation](https://signpath.org) program and was declined for now: the program looks for existing public adoption (stars, forks, contributors, outside discussions, sustained activity) and the project is new. It will apply again when it has more recognition. Until a certificate is issued, the sections below describe the **planned** signing policy; nothing is signed yet.

## Checking your download

Each release lists the SHA256 of every file under *SHA256 checksums*. The files are built by [GitHub Actions](.github/workflows/release.yml) from the tagged source, so the build log of each release is public. To compare a file you downloaded:

```powershell
Get-FileHash ".\BattlelogCampaignLauncher-Setup-x.y.z.exe" -Algorithm SHA256
```

The hash printed must be identical to the one in the release notes.

## What is signed (planned)

Only these release files, built by GitHub Actions ([`.github/workflows/release.yml`](.github/workflows/release.yml)) from the tagged source code in this repository:

- `Battlelog Campaign Launcher.exe` (built from [`launcher/Launcher.cs`](launcher/Launcher.cs))
- `BattlelogCampaignLauncher-Setup-<version>.exe` (built from [`installer/setup.iss`](installer/setup.iss))

The PowerShell scripts in `src/app` are plain text and are shipped as they are in this repository. Nothing built outside GitHub Actions is ever signed, and every signing request is approved manually by an approver.

## Team roles

| Role | Who |
|---|---|
| Committers and reviewers | [Repository members](../../graphs/contributors) |
| Approvers | Repository owner: [@IsidroPenh](https://github.com/IsidroPenh) |

Committers push to the repository. Changes from anyone else arrive as pull requests and are reviewed before merging. Approvers approve each signing request in SignPath. All members use multi-factor authentication on GitHub and SignPath.

## Privacy

This program will not transfer any information to other networked systems unless specifically requested by the user or the person installing or operating it.

When you launch a campaign, it only contacts:

- **battlelog.battlefield.com**, with your own Battlelog session, to request a one-time login code: the same requests the Battlelog website makes when you click *Play*.
- **The EA app on your own PC** (`127.0.0.1`), to start the game.

The setup assistant can also check whether a newer version exists, but only if you say yes when it asks the first time (you can change it in the options). That is one request to `api.github.com` for this project's latest release; nothing is downloaded or installed, and GitHub sees your IP address and the version number like in any web request.

There is no telemetry or analytics. Your Battlelog session is stored only on your PC, encrypted for your Windows user, and the uninstaller deletes it. Battlelog and the EA app are run by Electronic Arts under [EA's privacy policy](https://www.ea.com/legal/privacy-policy).

## Checking a signature (once releases are signed)

```powershell
Get-AuthenticodeSignature ".\Battlelog Campaign Launcher.exe" | Format-List Status, SignerCertificate
```

