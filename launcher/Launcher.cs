// Battlelog Campaign Launcher.exe
// A tiny Windows launcher with the app icon. It runs the PowerShell scripts in the "app" folder next to it
// (or next to it, when there is no "app" folder) without showing a console window:
//   "Battlelog Campaign Launcher.exe"              opens the setup assistant (Setup.ps1)
//   "Battlelog Campaign Launcher.exe" -Game bfh    launches a campaign (Launch-Campaign.ps1), bf3 | bf4 | bfh
//   "Battlelog Campaign Launcher.exe" -Game bfh -Join <server link or GUID>   joins a multiplayer server (experimental)
// Kept C# 5 compatible so it builds with the csc.exe that ships with Windows (.NET Framework 4).
using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;

[assembly: AssemblyTitle("Battlelog Campaign Launcher")]
[assembly: AssemblyProduct("Battlelog Campaign Launcher")]
[assembly: AssemblyDescription("Launches the Battlefield campaigns without Battlelog in the browser")]

static class Program
{
    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    static extern int MessageBoxW(IntPtr hWnd, string text, string caption, uint type);

    static void ShowError(string text)
    {
        MessageBoxW(IntPtr.Zero, text, "Battlelog Campaign Launcher", 0x10); // MB_ICONERROR
    }

    [STAThread]
    static int Main(string[] args)
    {
        string exeDir = AppDomain.CurrentDomain.BaseDirectory;
        string dir = Path.Combine(exeDir, "app");
        if (!File.Exists(Path.Combine(dir, "Setup.ps1"))) { dir = exeDir; }
        string ps = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.System), @"WindowsPowerShell\v1.0\powershell.exe");

        string game = null;
        string join = null;
        for (int i = 0; i < args.Length; i++)
        {
            string a = args[i].TrimStart('-', '/').ToLowerInvariant();
            if (a == "game" && i + 1 < args.Length) { game = args[++i].ToLowerInvariant(); }
            else if (a == "join" && i + 1 < args.Length) { join = args[++i].Replace("\"", ""); }
        }

        string script;
        string arguments;
        if (game == null)
        {
            script = Path.Combine(dir, "Setup.ps1");
            arguments = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File \"" + script + "\"";
        }
        else
        {
            if (game != "bf3" && game != "bf4" && game != "bfh")
            {
                ShowError("Unknown game \"" + game + "\". Use bf3, bf4 or bfh.");
                return 2;
            }
            script = Path.Combine(dir, "Launch-Campaign.ps1");
            arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + script + "\" -Game " + game;
            if (!string.IsNullOrEmpty(join)) { arguments += " -Join \"" + join + "\""; }
        }

        if (!File.Exists(script))
        {
            ShowError("Cannot find " + Path.GetFileName(script) + " in the \"app\" folder next to this program.\n\n" + exeDir);
            return 1;
        }

        ProcessStartInfo psi = new ProcessStartInfo(ps, arguments);
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        psi.WorkingDirectory = dir;
        Process.Start(psi);
        return 0;
    }
}
