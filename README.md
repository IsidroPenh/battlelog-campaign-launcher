# Battlelog Campaign Launcher

> **Just want to play?** Download the installer from **[Releases](../../releases/latest)** and run it. The files on this page are the source code; you don't need them.

[Download](../../releases/latest) · [Code signing and checksums](CODE_SIGNING.md) · [Contributing](CONTRIBUTING.md)

Start the **single-player campaign** of **Battlefield Hardline**, **Battlefield 4** and **Battlefield 3** on PC with one click (a desktop shortcut or a Playnite button) instead of going through Battlelog in a browser. You can also **join a multiplayer server directly** with a shortcut per server (experimental, tested on Hardline).

On PC these games still launch through [Battlelog](https://battlelog.battlefield.com), a website. Today that usually means Steam opens the EA app, the EA app opens your browser, you click *Campaign* on Battlelog, and quite often you end up in a loop between the EA app and the website. This tool does the same steps Battlelog does, without the browser.

| Game | Status |
|---|---|
| Battlefield Hardline | ✅ Tested |
| Battlefield 4 | ⚠️ Should work, not tested yet |
| Battlefield 3 | ⚠️ Should work, not tested yet |

Joining a server is verified on Hardline only.

BF3 and BF4 use the same Battlelog launcher code as Hardline (this tool copies its small per-game differences), but nobody has confirmed them yet. If you try one, please open an issue saying whether it worked, with your `launcher.log`.

> **Not affiliated with EA or DICE.** This does not crack, patch or bypass anything: you still need to own the game, have the EA app installed and signed in, and have a Battlelog account. It only automates the requests the Battlelog web page makes when you click *Play*. EA can change Battlelog or the EA app at any time and break it.

## Requirements

- Windows 10 (1803 or newer) or Windows 11. Uses the built-in Windows PowerShell 5.1 and `curl.exe`.
- The **EA app**, signed in, with the game installed. Copies bought on Steam or played through EA Play work too, since they launch through the EA app.
- Having launched the game at least once from Battlelog, so your Battlelog soldier exists.

## Install

1. Open the **[Releases](../../releases/latest)** page and download **`BattlelogCampaignLauncher-Setup-x.y.z.exe`**.
2. Run it. It installs for your Windows user only, without admin rights, and adds *Battlelog Campaign Launcher* to the Start menu (and to the desktop, if you tick that box).
   > Windows SmartScreen may say it *protected your PC*: the installer is **not code-signed** (see below), and new files need some downloads before SmartScreen trusts them. Click **More info > Run anyway**. The installer is built automatically from this repository's source by GitHub Actions, and every release lists the SHA256 of each file so you can [check your download](CODE_SIGNING.md#checking-your-download).
3. When it finishes, the **setup assistant** opens. Next time, open it from the Start menu.

Prefer no installer? Download **`BattlelogCampaignLauncher-Portable-x.y.z.zip`** instead, extract it to a folder that will stay put and double-click **`Battlelog Campaign Launcher.exe`** (the folder also has a short *HOW TO START.txt*).

## Setup assistant

1. **Connect Battlelog** (step 1):
   1. Click **Open Battlelog** and sign in with your EA account.
   2. Press **F12**:
      - Chrome / Edge: **Application** tab > **Cookies** > `https://battlelog.battlefield.com`
      - Firefox: **Storage** tab > **Cookies** > `https://battlelog.battlefield.com`
   3. Find the cookie named **`beaker.session.id`** (the **Copy name** button copies it, for the filter box) and copy its **Value**.
   4. Paste it in the assistant and click **Connect**. It should say *Connected as \<your soldier\>*.
2. **Your games** (step 2): every game shows whether it is installed. Click **Play** to try it, **Desktop shortcut** to create a shortcut, or **Playnite** for the Playnite settings. **Desktop shortcuts for all installed games** creates them all at once, and **Add Setup to the desktop** adds a shortcut to this assistant. Next time you open the setup it goes straight to this page.
3. **Join a multiplayer server** (optional, same page): choose the game, paste the address of a server page and click **Join**, or **Desktop shortcut** for a one-click shortcut named after the server. To get the address, open Battlelog's server list, click the server, choose **View full server page** and copy the address from your browser's address bar.

> ⚠️ The `beaker.session.id` value **is your Battlelog login**. Anyone who has it can use your Battlelog account. Never post it in an issue, a screenshot or a chat. The setup saves it in `cookie.dat`, encrypted with Windows DPAPI so only your Windows user on your PC can read it, and uninstalling deletes it.

The cookie stops working if you log out of Battlelog, and it can expire on its own after a while. When that happens the launcher shows an error saying so: open the setup, paste a fresh value and click *Connect* again.

## Playnite

The setup assistant's **Playnite** button copies the arguments to your clipboard and shows these values. In Playnite, right-click the game > **Edit** > **Actions** > add an action:

| Field | Value |
|---|---|
| Type | File |
| Path | `<install folder>\Battlelog Campaign Launcher.exe` |
| Arguments | `-Game bfh` |
| Working directory | the install folder (by default `%LOCALAPPDATA%\Programs\Battlelog Campaign Launcher`) |
| Tracking mode | **Directory**, with the game install folder as tracking path |

Mark it as the *Play* action. Use `-Game bf4` or `-Game bf3` for the other games. Directory tracking is needed because the game is started by the EA app, not by the script.

## Command line

```powershell
"%LOCALAPPDATA%\Programs\Battlelog Campaign Launcher\Battlelog Campaign Launcher.exe" -Game bfh   # bf3 | bf4 | bfh
```

Without arguments the exe opens the setup assistant. It only starts the PowerShell scripts next to it, without a console window; you can also run them directly:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File Launch-Campaign.ps1 -Game bfh
```

Add `-Quiet` to write errors only to the log, without message boxes.

### Join a multiplayer server (experimental)

```powershell
"%LOCALAPPDATA%\Programs\Battlelog Campaign Launcher\Battlelog Campaign Launcher.exe" -Game bfh -Join "https://battlelog.battlefield.com/bfh/servers/show/pc/<server-guid>/"
```

You can also do this from the setup assistant: paste the server link in the *Join a multiplayer server* box and click *Join*, or *Desktop shortcut* to get a shortcut named after the server.

`-Join` takes the Battlelog page link of a server (or just its GUID) and joins it directly, so you can make one shortcut per favorite server. To get the link: in the Battlelog server list, click the server and then **View full server page**, and copy the address from your browser's address bar (the page of the server, not the list). Servers with a password are not supported yet. It is verified on Battlefield Hardline only; BF3/BF4 may need small changes, and reports are welcome.

## Options

`config.json` is created in the install folder when you change an option in the setup assistant:

| Key | Default | What it does |
|---|---|---|
| `focusWindow` | `true` | Brings the game window to the front once it has loaded. The game starts with `-Origin_NoAppFocus`, so it otherwise stays behind other windows. |
| `restartEaAppIfBusy` | `true` | If the EA app answers `ANOTHER_REQUEST_IS_ACTIVE` (it often keeps an old launch open after the game closes), restart it and try again. |
| `checkUpdates` | *(asks once)* | Lets the setup assistant check GitHub for a newer release when it opens and show a link to it. Nothing is downloaded or installed, and nothing is sent unless you answer yes. Only in installed or portable builds, not when running from source. |
| `eaDesktopPath` | *(auto)* | Path to `EADesktop.exe`, if it is not in the default location. |

If the EA app is closed, the launcher starts it and waits until you are signed in.

## Uninstall

*Settings > Apps > Battlelog Campaign Launcher > Uninstall* (or *Uninstall* in its Start menu folder). It also deletes your saved Battlelog session, options and log. Desktop shortcuts created from the assistant are left on the desktop: delete them by hand. For the portable version, just delete the folder.

## Troubleshooting

Every launch writes to **`launcher.log`** (the setup assistant has an *Open log* button). It never contains your cookie or the login code, so you can share it in an issue.

| Problem | What to do |
|---|---|
| *The saved cookie has expired* | Open the setup, click *Back*, paste a fresh `beaker.session.id` and click *Connect*. |
| `ANOTHER_REQUEST_IS_ACTIVE` in the log | The EA app is stuck on an old launch. Leave `restartEaAppIfBusy` on, or restart the EA app yourself. |
| The game process runs but no window appears | Usually saved video settings the game cannot use (a resolution or monitor that no longer exists). Rename the `settings` folder in `Documents\BFH`, `Documents\Battlefield 4` or `Documents\Battlefield 3` (`OneDrive\Documents\...` if your Documents folder is synced). Overlays and background tools have also been reported to cause this. |
| Battlelog says *You are already running another Battlelog game* | Only happens on the website. The EA app still thinks the game is running: restart the EA app, or use this launcher, which handles it. |
| *Not installed, or not ready to play* | Check that the game shows as installed and up to date in the EA app. |

## How it works

When you click *Play campaign*, Battlelog's JavaScript does this, and `Launch-Campaign.ps1` does the same:

1. Asks Battlelog, with your session, for your soldier (`/{game}/launcher/playablepersona/`), the campaign command line (`/{game}/launcher/settings/`) and a **fresh single-use login code** (`/{game}/launcher/token/1/{personaId}`).
2. Asks the EA app's local API (`http://127.0.0.1:3215`) for the installed edition of the game (`/game/status`), then to launch it with that code (`/game/launch`), and follows the request until the EA app reports `GAME_LAUNCH_SUCCESS`.
3. Reads the game's state on `http://127.0.0.1:4219` until it reports `State_Game`, then brings the window to the front.

The command line is the one Battlelog builds:

```
-webMode SP -Origin_NoAppFocus --activate-webhelper -authCode <one-time code> -requestState State_ResumeCampaign -requestStateParams "<data personaref=\"<persona id>\" levelmode=\"sp\"></data>"
```

Because the code is single-use, a static shortcut with fixed arguments cannot work; the code has to be requested right before each launch. Hardline uses `-authCode` and BF3/BF4 use `-AuthCode`. Older games may also get an encrypted login token, which goes inside `requestStateParams` as `logintoken`, as Battlelog does.

The script only talks to `battlelog.battlefield.com` and to the EA app on your own PC.

## Repository layout

| Path | Purpose |
|---|---|
| `src/app/Setup.ps1` | Setup assistant |
| `src/app/Launch-Campaign.ps1` | The launcher |
| `src/app/lib/Common.ps1` | Shared code (game definitions, Battlelog and EA app requests) |
| `src/app/assets/app.ico` | App icon |
| `src/Setup.cmd` | Starts the setup assistant when running from source |
| `launcher/Launcher.cs`, `launcher/Version.cs` | Source of `Battlelog Campaign Launcher.exe`, a tiny launcher with the app icon that runs the scripts in `app\` without a console window (built by the release workflow) |
| `installer/setup.iss` | Inno Setup script for the installer |
| `installer/HOW TO START.txt` | Short instructions included in the portable zip |
| `installer/signpath-artifact-configuration.xml` | What SignPath signs inside each upload |
| `.github/workflows/release.yml` | Builds the exe, the installer and the portable zip for each release |

Created in the `app` folder on your PC, never committed: `cookie.dat` (your encrypted Battlelog session), `battlelog-cookie.txt` (optional plain-text alternative for manual setups), `config.json` and `launcher.log`.

## Code signing

Releases are **not code-signed yet**. A free certificate from the [SignPath Foundation](https://signpath.org) was requested and declined for now, because the project is too new to meet their public-visibility requirements; it can be requested again once the project has more adoption. Until then, every release lists the SHA256 of its files, and the installer is built by GitHub Actions from the tagged source. Details and how to verify a download are in [CODE_SIGNING.md](CODE_SIGNING.md).

## Contributing

Reports and pull requests are welcome, especially confirming Battlefield 3 and 4. See [CONTRIBUTING.md](CONTRIBUTING.md).

## License

[MIT](LICENSE): free to use, modify and share.
