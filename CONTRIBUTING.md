# Contributing

Thanks for helping! This is a small community tool and every report counts, especially for games that are not tested yet.

## Report whether a game works

Battlefield 3 and Battlefield 4 have not been confirmed yet. If you try one, open a **Game compatibility report** issue, whether it worked or not.

## Report a bug

Open a **Bug report** issue and attach your `launcher.log` (the setup assistant has an *Open log* button).

**Never post your `beaker.session.id` cookie, `cookie.dat`, `battlelog-cookie.txt` or a browser network capture (`.har`).** They contain your Battlelog login. `launcher.log` is safe: it never contains the cookie or the login code.

## Send a change

1. Fork the repository and create a branch.
2. Keep it compatible with **Windows PowerShell 5.1** (the version built into Windows), with no extra modules to install.
3. Keep `.ps1` files ASCII-only with CRLF line endings (`.gitattributes` takes care of the line endings).
4. Test the launch with at least one game and say which one in the pull request.
5. Open a pull request explaining what changed and why.

Game-specific values (title IDs, process names, command-line differences) live in `$BL_Games` in `src/app/lib/Common.ps1`. They come from Battlelog's own launcher JavaScript; please mention where a new value comes from.

## Ideas welcome

- Confirmation and fixes for BF3 / BF4.
- Multiplayer or co-op launching (Battlelog uses the same flow with other `requestState` values).
- A way to refresh the Battlelog session without copying the cookie by hand.

## Run from source

Clone the repository and run `src\Setup.cmd`. Your session, options and log are created inside `src\app\` and are ignored by git.

Optional: build the exe launcher into `src\` with the C# compiler that ships with Windows:

```powershell
& "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe" /nologo /target:winexe /win32icon:src\app\assets\app.ico "/out:src\Battlelog Campaign Launcher.exe" launcher\Launcher.cs launcher\Version.cs
```

Keep `launcher/Launcher.cs` C# 5 compatible, since that compiler is old.

## Publishing a release

1. Add a section for the new version at the top of [CHANGELOG.md](CHANGELOG.md) (`## [1.2.0] - 2026-12-12`, with *Added*, *Changed* or *Fixed* lists). The release page shows that section.
2. Create and push a tag (the version comes from the tag, there is nothing else to edit):
   ```
   git tag v1.0.0
   git push origin v1.0.0
   ```
3. The **Release** workflow builds `BattlelogCampaignLauncher-Setup-1.0.0.exe` and `BattlelogCampaignLauncher-Portable-1.0.0.zip` on GitHub Actions and publishes them as a GitHub release. *Actions > Release > Run workflow* builds them without publishing, for testing.

## Code signing setup (maintainers)

> **Status:** the SignPath Foundation application was declined for now (not enough public adoption yet). Reapply when the project has more stars, outside discussions and activity; until then releases are unsigned and list SHA256 checksums.

Planned setup through the free [SignPath Foundation](https://signpath.org) program (or any other certificate, adapting the workflow). One-time setup:

1. Turn on two-factor authentication on GitHub (required for every member).
2. Publish at least one release (unsigned) and fill in the approver in [CODE_SIGNING.md](CODE_SIGNING.md).
3. Apply at <https://signpath.org/apply> with the repository URL.
4. Once accepted, in SignPath (with two-factor authentication on):
   - install the **SignPath GitHub App** on this repository;
   - add the predefined **GitHub.com trusted build system** and link it to the project;
   - use [`installer/signpath-artifact-configuration.xml`](installer/signpath-artifact-configuration.xml) as the artifact configuration;
   - create an API token for a user with submitter rights.
5. In GitHub: *Settings > Secrets and variables > Actions*:
   - secret `SIGNPATH_API_TOKEN`;
   - variables `SIGNPATH_ORGANIZATION_ID`, `SIGNPATH_PROJECT_SLUG`, `SIGNPATH_SIGNING_POLICY_SLUG`.
6. Push a new tag. The workflow pauses twice (launcher, then installer) until an approver approves each signing request in SignPath, then publishes the signed files.
7. Update the *Status* note in CODE_SIGNING.md and the "Code signing" section of the README to say releases are signed.

Until the variables exist, the workflow skips signing and publishes unsigned files.
