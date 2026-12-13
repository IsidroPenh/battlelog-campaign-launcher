<#
.SYNOPSIS
    Setup assistant for Battlelog Campaign Launcher (start it with Setup.cmd).
    Step 1 saves your Battlelog session; step 2 lists your games, launches them,
    creates desktop shortcuts and gives the settings for Playnite.
#>
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# Own taskbar identity: without it Windows groups the window under powershell.exe and shows its icon.
try {
    Add-Type -Namespace BCL -Name Shell -MemberDefinition '[DllImport("shell32.dll", CharSet = CharSet.Unicode)] public static extern int SetCurrentProcessExplicitAppUserModelID(string id);'
    [void][BCL.Shell]::SetCurrentProcessExplicitAppUserModelID('BattlelogCampaignLauncher.Setup')
} catch {}

trap {
    [void][System.Windows.MessageBox]::Show("Setup failed:`n`n$_", 'Battlelog Campaign Launcher', 'OK', 'Error')
    exit 1
}

$AppRoot = $PSScriptRoot
. (Join-Path $AppRoot 'lib\Common.ps1')

$Cfg          = Read-AppConfig
$LaunchScript = Get-AppPath 'Launch-Campaign.ps1'
$PsExe        = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$script:Account = $null

# The exe sits one level up, next to the "app" folder (or next to the scripts in older layouts).
$LauncherExe = Join-Path (Split-Path $AppRoot -Parent) 'Battlelog Campaign Launcher.exe'
if (-not (Test-Path -LiteralPath $LauncherExe)) { $LauncherExe = Get-AppPath 'Battlelog Campaign Launcher.exe' }

# What shortcuts, Play and Playnite should run. The small exe (built by the release workflow) shows the
# app icon and starts PowerShell without a console flash; without it, PowerShell is used directly.
function Get-LaunchTarget([string]$Game = '', [string]$Join = '') {
    if (Test-Path -LiteralPath $LauncherExe) {
        if ($Game) {
            $a = "-Game $Game"
            if ($Join) { $a += " -Join `"$Join`"" }
            return @{ Path = $LauncherExe; Args = $a }
        }
        return @{ Path = $LauncherExe; Args = '' }
    }
    if ($Game) { return @{ Path = $PsExe; Args = (Get-LaunchArgs $Game $Join) } }
    return @{ Path = $PsExe; Args = ('-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File "{0}"' -f (Get-AppPath 'Setup.ps1')) }
}

function Get-LaunchArgs([string]$Game, [string]$Join = '') {
    $a = ('-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "{0}" -Game {1}' -f $LaunchScript, $Game)
    if ($Join) { $a += " -Join `"$Join`"" }
    return $a
}

# ---------------------------------------------------------------- layout

[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Battlelog Campaign Launcher" Width="700" SizeToContent="Height" MinHeight="400"
        ResizeMode="CanMinimize" WindowStartupLocation="CenterScreen"
        Background="#111317" Foreground="#E8EAED" FontFamily="Segoe UI" FontSize="13">
  <Window.Resources>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="Background" Value="#2A2F37"/>
      <Setter Property="Padding" Value="14,7"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="Bd" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="Bd" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="Bd" Property="Opacity" Value="0.35"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#F28C28"/>
      <Setter Property="Foreground" Value="#111317"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
    <Style TargetType="TextBox">
      <Setter Property="Background" Value="#111317"/>
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="BorderBrush" Value="#3A404A"/>
      <Setter Property="CaretBrush" Value="#E8EAED"/>
      <Setter Property="Padding" Value="8,6"/>
    </Style>
    <Style TargetType="PasswordBox">
      <Setter Property="Background" Value="#111317"/>
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="BorderBrush" Value="#3A404A"/>
      <Setter Property="CaretBrush" Value="#E8EAED"/>
      <Setter Property="Padding" Value="8,6"/>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#E8EAED"/>
    </Style>
    <Style TargetType="RadioButton">
      <Setter Property="Foreground" Value="#E8EAED"/>
      <Setter Property="Margin" Value="0,0,18,0"/>
      <Setter Property="VerticalContentAlignment" Value="Center"/>
    </Style>
    <Style x:Key="Num" TargetType="Border">
      <Setter Property="Width" Value="24"/>
      <Setter Property="Height" Value="24"/>
      <Setter Property="CornerRadius" Value="12"/>
      <Setter Property="Background" Value="#2A2F37"/>
      <Setter Property="VerticalAlignment" Value="Top"/>
      <Setter Property="Margin" Value="0,0,12,0"/>
    </Style>
  </Window.Resources>

  <Grid Margin="28,22,28,20">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <StackPanel Grid.Row="0">
      <TextBlock Text="Battlelog Campaign Launcher" FontSize="22" FontWeight="SemiBold"/>
      <TextBlock Text="Play the Battlefield campaigns with one click, without Battlelog in your browser." Foreground="#9AA0A6" Margin="0,4,0,0"/>
    </StackPanel>

    <StackPanel Grid.Row="1" Orientation="Horizontal" Margin="0,18,0,14">
      <Border x:Name="Step1Dot" Width="24" Height="24" CornerRadius="12" Background="#F28C28">
        <TextBlock x:Name="Step1Num" Text="1" FontWeight="Bold" Foreground="#111317" HorizontalAlignment="Center" VerticalAlignment="Center"/>
      </Border>
      <TextBlock x:Name="Step1Label" Text="Connect Battlelog" FontWeight="SemiBold" Margin="8,0,0,0" VerticalAlignment="Center"/>
      <Border Width="40" Height="2" Background="#2C313A" Margin="14,0" VerticalAlignment="Center"/>
      <Border x:Name="Step2Dot" Width="24" Height="24" CornerRadius="12" Background="#2A2F37">
        <TextBlock x:Name="Step2Num" Text="2" FontWeight="Bold" Foreground="#9AA0A6" HorizontalAlignment="Center" VerticalAlignment="Center"/>
      </Border>
      <TextBlock x:Name="Step2Label" Text="Your games" Foreground="#9AA0A6" Margin="8,0,0,0" VerticalAlignment="Center"/>
    </StackPanel>

    <!-- Page 1: Battlelog session -->
    <Border x:Name="Page1" Grid.Row="2" Background="#1A1D23" CornerRadius="10" Padding="22">
      <StackPanel>
        <TextBlock Text="Connect your Battlelog account" FontSize="16" FontWeight="SemiBold"/>
        <TextBlock Foreground="#9AA0A6" Margin="0,4,0,18" TextWrapping="Wrap"
                   Text="The launcher uses your Battlelog session to ask for a fresh login code every time you play. You only do this once."/>

        <Grid Margin="0,0,0,14">
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Border Style="{StaticResource Num}"><TextBlock Text="1" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <TextBlock Grid.Column="1" TextWrapping="Wrap" VerticalAlignment="Center" Text="Open Battlelog in your browser and sign in with your EA account."/>
          <Button x:Name="BtnOpen" Grid.Column="2" Style="{StaticResource Btn}" Content="Open Battlelog" Margin="12,0,0,0"/>
        </Grid>

        <Grid Margin="0,0,0,14">
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <Border Style="{StaticResource Num}"><TextBlock Text="2" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <TextBlock Grid.Column="1" TextWrapping="Wrap" VerticalAlignment="Center">Press <Run FontWeight="Bold">F12</Run>. In Chrome or Edge open <Run FontWeight="Bold">Application &#x203A; Cookies</Run>, in Firefox <Run FontWeight="Bold">Storage &#x203A; Cookies</Run>, then pick battlelog.battlefield.com.</TextBlock>
        </Grid>

        <Grid Margin="0,0,0,14">
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <Border Style="{StaticResource Num}"><TextBlock Text="3" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <TextBlock Grid.Column="1" TextWrapping="Wrap" VerticalAlignment="Center">Find the cookie named <Run FontWeight="Bold" Foreground="#F28C28">beaker.session.id</Run> and copy its <Run FontWeight="Bold">Value</Run>.</TextBlock>
          <Button x:Name="BtnCopyName" Grid.Column="2" Style="{StaticResource Btn}" Content="Copy name" Margin="12,0,0,0" ToolTip="Copies beaker.session.id so you can paste it in the cookie filter box"/>
        </Grid>

        <Grid Margin="0,0,0,6">
          <Grid.ColumnDefinitions><ColumnDefinition Width="Auto"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
          <Border Style="{StaticResource Num}"><TextBlock Text="4" HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
          <TextBlock Grid.Column="1" VerticalAlignment="Center" Text="Paste it here and click Connect."/>
        </Grid>

        <Grid Margin="36,6,0,0">
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <PasswordBox x:Name="PwdCookie" Grid.Column="0" VerticalContentAlignment="Center"/>
          <TextBox x:Name="TxtCookie" Grid.Column="0" Visibility="Collapsed" VerticalContentAlignment="Center"/>
          <Button x:Name="BtnPaste" Grid.Column="1" Style="{StaticResource Btn}" Content="Paste" Margin="8,0,0,0"/>
          <Button x:Name="BtnShow" Grid.Column="2" Style="{StaticResource Btn}" Content="Show" Margin="8,0,0,0"/>
        </Grid>

        <StackPanel Orientation="Horizontal" Margin="36,14,0,0">
          <Button x:Name="BtnConnect" Style="{StaticResource Primary}" Content="Connect" Padding="22,8"/>
          <TextBlock x:Name="TxtStatus1" Margin="14,0,0,0" VerticalAlignment="Center" TextWrapping="Wrap" MaxWidth="440"/>
        </StackPanel>

        <Border Background="#20242B" CornerRadius="6" Padding="12,10" Margin="0,18,0,0">
          <TextBlock Foreground="#9AA0A6" FontSize="12" TextWrapping="Wrap">This value is your Battlelog login: never share it. It is saved encrypted for your Windows user and only sent to battlelog.battlefield.com. If you log out of Battlelog it stops working; just come back here and paste the new one.</TextBlock>
        </Border>
      </StackPanel>
    </Border>

    <!-- Page 2: games -->
    <Border x:Name="Page2" Grid.Row="2" Background="#1A1D23" CornerRadius="10" Padding="22" Visibility="Collapsed">
      <StackPanel>
        <Border x:Name="UpdateBar" Visibility="Collapsed" Background="#2A2217" BorderBrush="#F28C28" BorderThickness="1"
                CornerRadius="6" Padding="12,8" Margin="0,0,0,14">
          <Grid>
            <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
            <TextBlock x:Name="TxtUpdate" VerticalAlignment="Center" TextWrapping="Wrap"/>
            <Button x:Name="BtnUpdate" Grid.Column="1" Style="{StaticResource Btn}" Content="View release" Padding="12,5" Margin="12,0,0,0"/>
          </Grid>
        </Border>
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <StackPanel>
            <TextBlock Text="Your games" FontSize="16" FontWeight="SemiBold"/>
            <TextBlock x:Name="TxtAccount" Foreground="#9AA0A6" Margin="0,4,0,0"/>
          </StackPanel>
          <Button x:Name="BtnRefresh" Grid.Column="1" Style="{StaticResource Btn}" Content="Refresh" VerticalAlignment="Top"/>
        </Grid>

        <StackPanel x:Name="GameList" Margin="0,16,0,0"/>

        <TextBlock Foreground="#9AA0A6" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,0"
                   Text="Battlefield Hardline is tested. Battlefield 3 and 4 use the same Battlelog code but are not confirmed yet: if you try one, please report it on GitHub."/>

        <Border Height="1" Background="#2C313A" Margin="0,16,0,14"/>
        <TextBlock Text="Join a multiplayer server" FontWeight="SemiBold"/>
        <TextBlock Foreground="#9AA0A6" FontSize="12" TextWrapping="Wrap" Margin="0,2,0,8"
                   Text="In Battlelog, click a server in the list, then View full server page, and paste its address here (experimental, tested on Hardline). Join it now, or make a desktop shortcut that joins it in one click."/>
        <StackPanel Orientation="Horizontal" Margin="0,0,0,8">
          <TextBlock Text="Game:" Foreground="#9AA0A6" Margin="0,0,12,0" VerticalAlignment="Center"/>
          <RadioButton x:Name="RdoJoinBfh" Content="Battlefield Hardline" IsChecked="True" GroupName="JoinGame"/>
          <RadioButton x:Name="RdoJoinBf4" Content="Battlefield 4" GroupName="JoinGame"/>
          <RadioButton x:Name="RdoJoinBf3" Content="Battlefield 3" GroupName="JoinGame"/>
        </StackPanel>
        <Grid>
          <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
          <TextBox x:Name="TxtServer" Grid.Column="0" VerticalContentAlignment="Center"/>
          <Button x:Name="BtnServerPaste" Grid.Column="1" Style="{StaticResource Btn}" Content="Paste" Margin="8,0,0,0"/>
          <Button x:Name="BtnServerShortcut" Grid.Column="2" Style="{StaticResource Btn}" Content="Desktop shortcut" Margin="8,0,0,0"/>
          <Button x:Name="BtnServerJoin" Grid.Column="3" Style="{StaticResource Primary}" Content="Join" Padding="22,7" Margin="8,0,0,0"/>
        </Grid>

        <StackPanel Orientation="Horizontal" Margin="0,16,0,0">
          <Button x:Name="BtnAllShortcuts" Style="{StaticResource Btn}" Content="Desktop shortcuts for all installed games"/>
          <Button x:Name="BtnSetupShortcut" Style="{StaticResource Btn}" Content="Add Setup to the desktop" Margin="8,0,0,0"/>
        </StackPanel>

        <Border Height="1" Background="#2C313A" Margin="0,16"/>

        <CheckBox x:Name="ChkFocus" Content="Bring the game window to the front once it has loaded"/>
        <CheckBox x:Name="ChkRestart" Margin="0,10,0,0" Content="Restart the EA app automatically when it gets stuck on an old launch"/>
        <CheckBox x:Name="ChkUpdates" Margin="0,10,0,0" Content="Tell me when a new version is available (asks GitHub when this window opens)"/>

        <TextBlock x:Name="TxtStatus2" Margin="0,16,0,0" TextWrapping="Wrap"/>
      </StackPanel>
    </Border>

    <Grid Grid.Row="3" Margin="0,16,0,0">
      <Button x:Name="BtnLog" Style="{StaticResource Btn}" Content="Open log" HorizontalAlignment="Left"/>
      <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
        <Button x:Name="BtnBack" Style="{StaticResource Btn}" Content="Back" Margin="0,0,8,0" Visibility="Collapsed"/>
        <Button x:Name="BtnNext" Style="{StaticResource Primary}" Content="Next" Padding="22,8"/>
      </StackPanel>
    </Grid>
  </Grid>
</Window>
'@

$CardXaml = @'
<Border xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Background="#20242B" CornerRadius="8" Padding="16,12" Margin="0,0,0,10">
  <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
    <StackPanel VerticalAlignment="Center">
      <TextBlock Text="{GAMENAME}" FontSize="15" FontWeight="SemiBold" Foreground="#E8EAED"/>
      <StackPanel Orientation="Horizontal" Margin="0,4,0,0">
        <Ellipse x:Name="Dot" Width="8" Height="8" Fill="#9AA0A6" VerticalAlignment="Center"/>
        <TextBlock x:Name="Status" Text="Checking..." Foreground="#9AA0A6" FontSize="12" Margin="6,0,0,0"/>
      </StackPanel>
    </StackPanel>
    <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
      <Button x:Name="Shortcut" Content="Desktop shortcut" Margin="0,0,8,0"/>
      <Button x:Name="Playnite" Content="Playnite" Margin="0,0,8,0"/>
      <Button x:Name="Play" Content="&#x25B6;  Play" Padding="18,7"/>
    </StackPanel>
  </Grid>
</Border>
'@

$win = [Windows.Markup.XamlReader]::Load((New-Object System.Xml.XmlNodeReader $xaml))
try { $win.Icon = [System.Windows.Media.Imaging.BitmapFrame]::Create((New-Object System.Uri (Get-AppIcon))) } catch {}
$ui = @{}
foreach ($n in 'Step1Dot', 'Step1Num', 'Step1Label', 'Step2Dot', 'Step2Num', 'Step2Label', 'Page1', 'Page2',
               'BtnOpen', 'BtnCopyName', 'PwdCookie', 'TxtCookie', 'BtnPaste', 'BtnShow', 'BtnConnect', 'TxtStatus1',
               'TxtAccount', 'BtnRefresh', 'GameList', 'TxtServer', 'RdoJoinBfh', 'RdoJoinBf4', 'RdoJoinBf3', 'BtnServerPaste', 'BtnServerShortcut', 'BtnServerJoin', 'BtnAllShortcuts', 'BtnSetupShortcut', 'ChkFocus', 'ChkRestart', 'ChkUpdates', 'UpdateBar', 'TxtUpdate', 'BtnUpdate', 'TxtStatus2', 'BtnLog', 'BtnBack', 'BtnNext') {
    $ui[$n] = $win.FindName($n)
}

# ---------------------------------------------------------------- helpers

$BrushConv = New-Object System.Windows.Media.BrushConverter
function Get-Brush([string]$Hex) { return $BrushConv.ConvertFromString($Hex) }
$Colors = @{ ok = '#4CC38A'; error = '#F06A6A'; warn = '#F2B84B'; info = '#9AA0A6'; text = '#E8EAED' }

function Update-UI {
    $win.Dispatcher.Invoke([action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
}

function Set-Status($Target, [string]$Text, [string]$Kind = 'info') {
    $Target.Text = $Text
    $Target.Foreground = Get-Brush $Colors[$Kind]
    Update-UI
}

function Set-Busy([bool]$Busy) {
    if ($Busy) { $win.Cursor = [System.Windows.Input.Cursors]::Wait } else { $win.Cursor = $null }
    Update-UI
}

function Get-CookieInput {
    if ($ui.TxtCookie.Visibility -eq 'Visible') { return $ui.TxtCookie.Text }
    return $ui.PwdCookie.Password
}

function Set-CookieInput([string]$Value) {
    $ui.TxtCookie.Text = $Value
    $ui.PwdCookie.Password = $Value
}

function Save-Options {
    $script:Cfg = Read-AppConfig   # re-read: the launcher may have saved game paths meanwhile
    $Cfg.focusWindow        = [bool]$ui.ChkFocus.IsChecked
    $Cfg.restartEaAppIfBusy = [bool]$ui.ChkRestart.IsChecked
    $Cfg.checkUpdates       = [bool]$ui.ChkUpdates.IsChecked
    Save-AppConfig $Cfg
}

# Persona lookups need a game section; use one the user has installed.
function Get-TestGame {
    if (Test-EaAppRunning) {
        foreach ($k in $BL_Games.Keys) { if ((Get-EaGameOffer $k).Installed) { return $k } }
    }
    return 'bf4'
}

function Show-Page([int]$Page, [switch]$NoRefresh) {
    $on = Get-Brush '#F28C28'; $off = Get-Brush '#2A2F37'; $dark = Get-Brush '#111317'; $muted = Get-Brush $Colors.info; $text = Get-Brush $Colors.text
    if ($Page -eq 1) {
        $ui.Page1.Visibility = 'Visible';   $ui.Page2.Visibility = 'Collapsed'
        $ui.Step1Dot.Background = $on;      $ui.Step1Num.Foreground = $dark; $ui.Step1Label.Foreground = $text
        $ui.Step2Dot.Background = $off;     $ui.Step2Num.Foreground = $muted; $ui.Step2Label.Foreground = $muted
        $ui.BtnBack.Visibility = 'Collapsed'
        $ui.BtnNext.Content = 'Next'
        $ui.BtnNext.IsEnabled = [bool](Read-SessionId)
    } else {
        $ui.Page1.Visibility = 'Collapsed'; $ui.Page2.Visibility = 'Visible'
        $ui.Step1Dot.Background = $off;     $ui.Step1Num.Foreground = $muted; $ui.Step1Label.Foreground = $muted
        $ui.Step2Dot.Background = $on;      $ui.Step2Num.Foreground = $dark;  $ui.Step2Label.Foreground = $text
        $ui.BtnBack.Visibility = 'Visible'
        $ui.BtnNext.Content = 'Done'
        $ui.BtnNext.IsEnabled = $true
        if ($script:Account) { $ui.TxtAccount.Text = "Connected to Battlelog as $($script:Account)" }
        else { $ui.TxtAccount.Text = 'Battlelog session saved' }
        if (-not $NoRefresh) { Update-GameCards }
    }
    $script:Page = $Page
}

function New-DesktopShortcut([string]$Name, $Target, [string]$Description, [string]$Icon) {
    $lnkPath = Join-Path ([Environment]::GetFolderPath('Desktop')) ("$Name.lnk")
    $shell = New-Object -ComObject WScript.Shell
    $lnk = $shell.CreateShortcut($lnkPath)
    $lnk.TargetPath       = $Target.Path
    $lnk.Arguments        = $Target.Args
    $lnk.WorkingDirectory = $(if ($Target.Path -eq $PsExe) { $AppRoot } else { Split-Path $Target.Path -Parent })
    $lnk.Description      = $Description
    if ($Target.Path -eq $PsExe) { $lnk.WindowStyle = 7 }   # minimised, hides the console a bit better
    if ($Icon) { $lnk.IconLocation = $Icon }
    $lnk.Save()
}

# Asks the user to locate the game exe when it cannot be found automatically.
function Select-GameExe([string]$Game) {
    $g = $BL_Games[$Game]
    $exeName = "$($g.Processes[0]).exe"
    $answer = [System.Windows.MessageBox]::Show(
        "The setup could not find where $($g.Name) is installed, so the shortcut would have no game icon.`n`nLocate $exeName now?",
        'Game icon', 'YesNo', 'Question')
    if ($answer -ne 'Yes') { return $null }
    $dlg = New-Object Microsoft.Win32.OpenFileDialog
    $dlg.Title  = "Locate $exeName"
    $dlg.Filter = "$($g.Name) ($exeName)|$(($g.Processes | ForEach-Object { "$_.exe" }) -join ';')"
    if ($dlg.ShowDialog($win) -and (Test-GameExePath $Game $dlg.FileName)) {
        Save-GameExe $Game $dlg.FileName
        return $dlg.FileName
    }
    return $null
}

function New-GameShortcut([string]$Game, [switch]$AskForExe) {
    $g = $BL_Games[$Game]
    $exe = Find-GameExe $Game
    if ($exe) { Save-GameExe $Game $exe }
    elseif ($AskForExe) { $exe = Select-GameExe $Game }
    $icon = "$(Get-AppIcon),0"
    if ($exe) { $icon = "$exe,0" }
    New-DesktopShortcut ('{0} Campaign' -f $g.Name) (Get-LaunchTarget $Game) "$($g.Name) campaign (Battlelog Campaign Launcher)" $icon
}

# ---------------------------------------------------------------- game cards

$Cards = @{}
foreach ($k in $BL_Games.Keys) {
    $card = [Windows.Markup.XamlReader]::Parse($CardXaml.Replace('{GAMENAME}', $BL_Games[$k].Name))
    $c = @{ Root = $card; Dot = $card.FindName('Dot'); Status = $card.FindName('Status')
            Play = $card.FindName('Play'); Shortcut = $card.FindName('Shortcut'); Playnite = $card.FindName('Playnite') }
    $c.Play.Style     = $win.FindResource('Primary')
    $c.Shortcut.Style = $win.FindResource('Btn')
    $c.Playnite.Style = $win.FindResource('Btn')
    $c.Play.Tag = $k; $c.Shortcut.Tag = $k; $c.Playnite.Tag = $k
    [void]$ui.GameList.Children.Add($card)
    $Cards[$k] = $c
}

function Set-CardState($Card, [string]$Text, [string]$Kind, [bool]$Playable) {
    $Card.Status.Text = $Text
    $Card.Status.Foreground = Get-Brush $Colors[$Kind]
    $Card.Dot.Fill = Get-Brush $Colors[$Kind]
    $Card.Play.IsEnabled = $Playable
}

function Update-GameCards {
    Set-Busy $true
    try {
        $running  = Test-EaAppRunning
        $signedIn = $running -and (Test-EaAppSignedIn)
        foreach ($k in $BL_Games.Keys) {
            $c = $Cards[$k]
            if (-not $running)  { Set-CardState $c 'EA app is not running (Play will start it)' 'warn' $true; continue }
            if (-not $signedIn) { Set-CardState $c 'Sign in to the EA app' 'warn' $false; continue }
            $o = Get-EaGameOffer $k
            if ($o.Installed)   { Set-CardState $c 'Installed' 'ok' $true }
            elseif ($o.Any)     { Set-CardState $c 'Not installed' 'info' $false }
            else                { Set-CardState $c 'Not in your EA library' 'info' $false }
        }
    } finally { Set-Busy $false }
}

# ---------------------------------------------------------------- events: page 1

$ui.BtnOpen.Add_Click({ Start-Process 'https://battlelog.battlefield.com/' })

$ui.BtnCopyName.Add_Click({
    [System.Windows.Clipboard]::SetText('beaker.session.id')
    Set-Status $ui.TxtStatus1 'Copied. Paste it in the filter box of the cookie list to find it.' 'info'
})

$ui.BtnPaste.Add_Click({
    $t = [System.Windows.Clipboard]::GetText()
    if ($t) { Set-CookieInput $t.Trim() }
})

$ui.BtnShow.Add_Click({
    if ($ui.TxtCookie.Visibility -eq 'Visible') {
        $ui.PwdCookie.Password = $ui.TxtCookie.Text
        $ui.TxtCookie.Visibility = 'Collapsed'; $ui.PwdCookie.Visibility = 'Visible'
        $ui.BtnShow.Content = 'Show'
    } else {
        $ui.TxtCookie.Text = $ui.PwdCookie.Password
        $ui.PwdCookie.Visibility = 'Collapsed'; $ui.TxtCookie.Visibility = 'Visible'
        $ui.BtnShow.Content = 'Hide'
    }
})

$ui.BtnConnect.Add_Click({
    $sid = ConvertTo-SessionId (Get-CookieInput)
    if (-not $sid) { Set-Status $ui.TxtStatus1 'Paste the value of the beaker.session.id cookie first.' 'error'; return }
    Set-Busy $true
    Set-Status $ui.TxtStatus1 'Checking with Battlelog...' 'info'
    try {
        $p = Get-BattlelogPersona (Get-TestGame) $sid
        Save-SessionId $sid
        Set-CookieInput $sid
        $script:Account = $p.Name
        Set-Status $ui.TxtStatus1 ("Connected as {0}. Click Next." -f $p.Name) 'ok'
        $ui.BtnNext.IsEnabled = $true
    } catch {
        Set-Status $ui.TxtStatus1 $_.Exception.Message 'error'
    } finally { Set-Busy $false }
})

# ---------------------------------------------------------------- events: page 2

foreach ($k in $BL_Games.Keys) {
    $Cards[$k].Play.Add_Click({
        param($s, $e)
        Save-Options
        $t = Get-LaunchTarget $s.Tag
        Start-Process -FilePath $t.Path -ArgumentList $t.Args -WorkingDirectory $AppRoot -WindowStyle Hidden
        Set-Status $ui.TxtStatus2 ("Launching {0}... If nothing happens, click Open log." -f $BL_Games[$s.Tag].Name) 'info'
    })

    $Cards[$k].Shortcut.Add_Click({
        param($s, $e)
        New-GameShortcut $s.Tag -AskForExe
        Set-Status $ui.TxtStatus2 ("Shortcut created on your desktop: {0} Campaign" -f $BL_Games[$s.Tag].Name) 'ok'
    })

    $Cards[$k].Playnite.Add_Click({
        param($s, $e)
        $g = $BL_Games[$s.Tag]
        $t = Get-LaunchTarget $s.Tag
        [System.Windows.Clipboard]::SetText($t.Args)
        $exe = Find-GameExe $s.Tag
        if ($exe) { Save-GameExe $s.Tag $exe }
        $folder = 'the game install folder'
        if ($exe) { $folder = Split-Path $exe }
        $msg = @"
The Arguments line is already in your clipboard.

In Playnite, right-click $($g.Name) > Edit > Actions and add an action:

    Type:                File
    Path:                $($t.Path)
    Arguments:           (paste)
    Working directory:   $(Split-Path $t.Path -Parent)
    Tracking mode:       Directory
    Tracking path:       $folder

Mark it as the Play action. Directory tracking counts your play time,
because the game is started by the EA app and not by this script.
"@
        [void][System.Windows.MessageBox]::Show($msg, "Playnite - $($g.Name)", 'OK', 'Information')
    })
}

$ui.ChkFocus.IsChecked   = [bool]$Cfg.focusWindow
$ui.ChkRestart.IsChecked = [bool]$Cfg.restartEaAppIfBusy
$ui.ChkUpdates.IsChecked = [bool]$Cfg.checkUpdates
foreach ($chk in @($ui.ChkFocus, $ui.ChkRestart, $ui.ChkUpdates)) {
    $chk.Add_Checked({ Save-Options })
    $chk.Add_Unchecked({ Save-Options })
}

$ui.BtnRefresh.Add_Click({ Update-GameCards })

# ---- join a server: the game comes from the selector (pasting a link selects it automatically)
function Get-ServerTarget {
    $text = $ui.TxtServer.Text.Trim()
    $guid = ConvertTo-ServerGuid $text
    if (-not $guid) {
        Set-Status $ui.TxtStatus2 'Paste the address of the server page: click the server in Battlelog, then View full server page.' 'warn'
        return $null
    }
    $game = 'bfh'
    if ($ui.RdoJoinBf4.IsChecked) { $game = 'bf4' } elseif ($ui.RdoJoinBf3.IsChecked) { $game = 'bf3' }
    return @{ Game = $game; Guid = $guid }
}

# A pasted link already says which game it belongs to: select it for the user.
$ui.TxtServer.Add_TextChanged({
    if ($ui.TxtServer.Text -match 'battlelog\.battlefield\.com/(bf3|bf4|bfh)/') {
        switch ($Matches[1]) {
            'bf3' { $ui.RdoJoinBf3.IsChecked = $true }
            'bf4' { $ui.RdoJoinBf4.IsChecked = $true }
            default { $ui.RdoJoinBfh.IsChecked = $true }
        }
    }
})

$ui.BtnServerPaste.Add_Click({
    try { if ([System.Windows.Clipboard]::ContainsText()) { $ui.TxtServer.Text = [System.Windows.Clipboard]::GetText().Trim() } } catch {}
})

$ui.BtnServerJoin.Add_Click({
    $s = Get-ServerTarget
    if (-not $s) { return }
    Save-Options
    $t = Get-LaunchTarget $s.Game $s.Guid
    Start-Process -FilePath $t.Path -ArgumentList $t.Args -WorkingDirectory $AppRoot -WindowStyle Hidden
    Set-Status $ui.TxtStatus2 ("Joining the server in {0}... If nothing happens, click Open log." -f $BL_Games[$s.Game].Name) 'info'
})

$ui.BtnServerShortcut.Add_Click({
    $s = Get-ServerTarget
    if (-not $s) { return }
    $g = $BL_Games[$s.Game]
    # Name the shortcut after the server; fall back to the start of its id if Battlelog does not answer.
    $label = $s.Guid.Substring(0, 8)
    Set-Busy $true
    try {
        $sid = Read-SessionId
        if ($sid) { $label = [string](Get-BattlelogServer $s.Game $s.Guid $sid).name }
    } catch {} finally { Set-Busy $false }
    $label = ($label -replace '[^\p{L}\p{N} ._-]', '').Trim()
    if (-not $label) { $label = $s.Guid.Substring(0, 8) }
    if ($label.Length -gt 50) { $label = $label.Substring(0, 50).Trim() }
    $name = '{0} - {1}' -f $g.Name, $label
    $exe = Find-GameExe $s.Game
    $icon = "$(Get-AppIcon),0"
    if ($exe) { Save-GameExe $s.Game $exe; $icon = "$exe,0" }
    New-DesktopShortcut $name (Get-LaunchTarget $s.Game $s.Guid) "Join a $($g.Name) server (Battlelog Campaign Launcher)" $icon
    Set-Status $ui.TxtStatus2 "Shortcut created on your desktop: $name" 'ok'
})

$ui.BtnAllShortcuts.Add_Click({
    if (-not (Test-EaAppRunning)) { Set-Status $ui.TxtStatus2 'Open the EA app first, so the setup can see which games are installed.' 'warn'; return }
    Set-Busy $true
    try {
        $made = @()
        foreach ($k in $BL_Games.Keys) {
            if ((Get-EaGameOffer $k).Installed) { New-GameShortcut $k; $made += $BL_Games[$k].Name }
        }
        if ($made.Count) { Set-Status $ui.TxtStatus2 ('Shortcuts created on your desktop: ' + ($made -join ', ')) 'ok' }
        else { Set-Status $ui.TxtStatus2 'No installed games found in the EA app.' 'warn' }
    } finally { Set-Busy $false }
})

$ui.BtnSetupShortcut.Add_Click({
    New-DesktopShortcut 'Battlelog Campaign Launcher' (Get-LaunchTarget) 'Battlelog Campaign Launcher setup' "$(Get-AppIcon),0"
    Set-Status $ui.TxtStatus2 'Shortcut created on your desktop: Battlelog Campaign Launcher' 'ok'
})

# ---------------------------------------------------------------- events: footer

$ui.BtnLog.Add_Click({
    $log = Get-AppPath 'launcher.log'
    if (Test-Path $log) { Start-Process notepad.exe -ArgumentList "`"$log`"" }
    else { [void][System.Windows.MessageBox]::Show('There is no log yet: launch a game first.', 'Battlelog Campaign Launcher') }
})
$ui.BtnBack.Add_Click({ Show-Page 1 })
$ui.BtnNext.Add_Click({ if ($script:Page -eq 1) { Show-Page 2 } else { $win.Close() } })

# ---------------------------------------------------------------- start

$saved = Read-SessionId
if ($saved) {
    Set-CookieInput $saved
    Show-Page 2 -NoRefresh
} else {
    Show-Page 1
}
# ---- new version notice: one request to GitHub in the background; it only offers a link to the release page
$script:UpdateUrl = $null
function Start-UpdateCheck {
    $current = Get-AppVersion
    if (-not $current) { return }   # running from source: nothing to compare
    # Nothing is sent to GitHub unless the user agrees: ask once, and remember the answer.
    if ($null -eq $Cfg.checkUpdates) {
        $answer = [System.Windows.MessageBox]::Show(
            "Check GitHub for a newer version when this window opens?`n`nIt is one request to github.com; GitHub sees your IP address and the version you use, like any web request. Nothing is downloaded or installed. You can change this later in the options.",
            'Battlelog Campaign Launcher', 'YesNo', 'Question')
        $script:Cfg = Read-AppConfig
        $Cfg.checkUpdates = ($answer -eq 'Yes')
        Save-AppConfig $Cfg
        $ui.ChkUpdates.IsChecked = [bool]$Cfg.checkUpdates
    }
    if (-not [bool]$Cfg.checkUpdates) { return }
    $script:UpdateCur = $current
    $script:UpdateTmp = Join-Path $env:TEMP ("blcl-update-{0}.json" -f $PID)
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = 'curl.exe'
    $psi.Arguments = ('-s -m 6 -L -A "BattlelogCampaignLauncher/{0}" -H "Accept: application/vnd.github+json" -o "{1}" "{2}"' -f $current, $script:UpdateTmp, $ReleaseApi)
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    try { $script:UpdateProc = [System.Diagnostics.Process]::Start($psi) } catch { return }
    $script:UpdateTimer = New-Object System.Windows.Threading.DispatcherTimer
    $script:UpdateTimer.Interval = [TimeSpan]::FromMilliseconds(500)
    $script:UpdateTimer.Add_Tick({
        if (-not $script:UpdateProc.HasExited) { return }
        $script:UpdateTimer.Stop()
        try {
            if (Test-Path -LiteralPath $script:UpdateTmp) {
                $rel = Get-NewerRelease (Get-Content -LiteralPath $script:UpdateTmp -Raw) $script:UpdateCur
                Remove-Item -LiteralPath $script:UpdateTmp -Force -ErrorAction SilentlyContinue
                if ($rel) {
                    $script:UpdateUrl = $rel.Url
                    $ui.TxtUpdate.Text = ("Version {0} is available (you have {1})." -f $rel.Version, $script:UpdateCur)
                    $ui.UpdateBar.Visibility = 'Visible'
                }
            }
        } catch {}
    })
    $script:UpdateTimer.Start()
}
$ui.BtnUpdate.Add_Click({ if ($script:UpdateUrl) { Start-Process $script:UpdateUrl } })

# Fill the game list once the window is visible, so it opens instantly.
$win.Add_ContentRendered({
    if ($saved) { Update-GameCards } else { [void]$ui.PwdCookie.Focus() }
    Start-UpdateCheck
})
[void]$win.ShowDialog()
