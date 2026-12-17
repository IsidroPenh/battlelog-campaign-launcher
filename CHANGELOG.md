# Changelog

All notable changes to this project are listed here. The newest version is first.
Each release on GitHub shows the section of its version.

## [1.2.1] - 2026-12-16

### Changed
- Release notes now list the SHA256 of every file.
- README and CODE_SIGNING.md say plainly that releases are not code-signed yet.

## [1.2.0] - 2026-12-12

### Added
- Join a multiplayer server directly: `-Join <server page link or server GUID>`, for example `"Battlelog Campaign Launcher.exe" -Game bfh -Join <link>`. Experimental, verified on Battlefield Hardline only.
- The setup assistant has a *Join a multiplayer server* box: choose the game, paste the server page link (*View full server page* in Battlelog), then *Join* or create a desktop shortcut named after the server.
- Optional new-version notice in the setup assistant. It asks once; if you agree it makes one request to GitHub when Setup opens and shows a link to the release page. Nothing is downloaded or installed.

## [1.0.0] - 2026-12-12

### Added
- Start the Battlefield Hardline, Battlefield 4 and Battlefield 3 campaigns through the EA app without opening Battlelog in a browser.
- Setup assistant with desktop shortcuts, Playnite settings and the game icons.
- Installer (no admin rights needed) and portable zip.
