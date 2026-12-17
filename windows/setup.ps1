<#
  setup.ps1 - sets up and updates this PC. Start it with START-HERE.cmd.

  First time: after Windows Update and the AMD driver, run START-HERE.cmd from the USB stick.
  Later:      run windows\START-HERE.cmd in the repo copy (~\Projects\labilabi). It pulls the
              latest files, then applies them. Safe to run as often as you like.

  1. Get the latest repo files
  2. Seed app settings that the apps own afterwards (only if missing)
  3. Apps + Windows settings from configuration.winget, then update every app (one admin prompt)
  4. Clone the repo the first time, link config files, wallpaper, GlazeWM at sign-in, git, SSH
  5. Check list
#>
[CmdletBinding()]
param( [switch] $Admin )

$ErrorActionPreference = 'Continue';
$Repo    = Join-Path -Path $HOME -ChildPath 'Projects\labilabi';
$RepoUrl = 'https://github.com/itkrivoshei/labilabi.git';
$LabHost = 'tuf-f15';      # the lab laptop's name on Tailscale
$LabUser = 'itkrivoshei';

$Docs = [Environment]::GetFolderPath( 'MyDocuments' );

# Linked to the repo: edit them in the repo, run START-HERE again.
$Links = [ordered] @{
  'starship.toml'          = "$HOME\.config\starship.toml";
  'glazewm.yaml'           = "$HOME\.glzr\glazewm\config.yaml";
  'powershell-profile.ps1' = "$Docs\PowerShell\Microsoft.PowerShell_profile.ps1";
  'flowlauncher-theme.xaml' = "$env:APPDATA\FlowLauncher\Themes\Catppuccin Black.xaml";
};

# Copied once, before the app first starts. After that the app owns the file: change it in the app.
$Seeds = [ordered] @{
  'flowlauncher-settings.json' = "$env:APPDATA\FlowLauncher\Settings\Settings.json";
  'terminal-settings.json'     = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json";
};

# Windows apps you do not want. Setup removes them; a feature update can bring them back.
$Unwanted = 'Microsoft.GamingApp', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.Xbox.TCUI',
  'Microsoft.XboxIdentityProvider', 'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.WindowsCalculator', 'Microsoft.Copilot',
  'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.GetHelp', 'Microsoft.Getstarted',
  'Microsoft.MicrosoftOfficeHub', 'Microsoft.M365Companions', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MicrosoftStickyNotes',
  'Microsoft.OutlookForWindows', 'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos', 'Microsoft.Windows.DevHome', 'Microsoft.WindowsAlarms',
  'Microsoft.WindowsCamera', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsSoundRecorder', 'Microsoft.YourPhone', 'Microsoft.StartExperiencesApp',
  'Microsoft.WidgetsPlatformRuntime', 'MicrosoftWindows.Client.WebExperience', 'MicrosoftWindows.CrossDevice', 'MicrosoftCorporationII.QuickAssist',
  'MicrosoftCorporationII.MicrosoftFamily', 'MicrosoftCorporationII.Windows365', 'MSTeams', 'Clipchamp.Clipchamp', '7EE7776C.LinkedInforWindows';

function Write-Step( [string] $Text ) { Write-Host "`n== $Text" -ForegroundColor Magenta; }

function Update-SessionPath {
  $env:Path = [Environment]::GetEnvironmentVariable( 'Path', 'Machine' ) + ';' + [Environment]::GetEnvironmentVariable( 'Path', 'User' );
}

function Format-Check( [bool] $Ok, [string] $Good, [string] $Todo ) {
  if( $Ok ) { "OK    $Good" } else { "TODO  $Todo" }
}

$Checks = Join-Path -Path $env:TEMP -ChildPath 'pc-setup-checks.txt';

# ---------------------------------------------------------------------------------------------
# Administrator part: started by the user part below, in its own window.
# ---------------------------------------------------------------------------------------------
if( $Admin ) {
  Write-Step 'Apps and Windows settings (configuration.winget)';
  winget.exe configure --file "$PSScriptRoot\configuration.winget" --accept-configuration-agreements --disable-interactivity;

  Write-Step 'Update every app';
  winget.exe upgrade --all --silent --accept-source-agreements --accept-package-agreements --disable-interactivity;

  Write-Step 'Firefox: no telemetry or sponsored content, uBlock Origin';
  $firefox = "$env:ProgramFiles\Mozilla Firefox\distribution";
  if( Test-Path -LiteralPath ( Split-Path -Path $firefox -Parent ) ) {
    New-Item -Path $firefox -ItemType Directory -Force | Out-Null;
    Copy-Item -LiteralPath "$PSScriptRoot\config\firefox-policies.json" -Destination "$firefox\policies.json" -Force;
  }

  Write-Step 'Windows apps that came back';
  Get-AppxPackage -AllUsers | Where-Object { $_.Name -in $Unwanted } | ForEach-Object {
    Write-Host "   Removing $( $_.Name )";
    Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction SilentlyContinue;
  }
  Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -in $Unwanted } |
    Remove-AppxProvisionedPackage -Online -AllUsers -ErrorAction SilentlyContinue | Out-Null;

  # The agent remembers your SSH key after you unlock it once.
  Set-Service -Name 'ssh-agent' -StartupType Automatic;
  Start-Service -Name 'ssh-agent';

  # Hardware checks need administrator rights; the user part prints them.
  $speeds = @( Get-CimInstance -ClassName Win32_PhysicalMemory | ForEach-Object { $_.ConfiguredClockSpeed } );
  $secureBoot = $false; try { $secureBoot = Confirm-SecureBootUEFI -ErrorAction Stop; } catch { }
  $activated = Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" | Where-Object { $_.LicenseStatus -eq 1 };
  @(
    Format-Check ( $speeds.Count -and ( $speeds | Measure-Object -Minimum ).Minimum -ge 6000 ) 'Memory runs at 6000 MT/s (EXPO on).' "Memory runs at $( $speeds -join '/' ) MT/s. Turn on EXPO in the BIOS."
    Format-Check $secureBoot 'Secure Boot is on.' 'Secure Boot is off. Turn it on in the BIOS (FACEIT needs it).'
    Format-Check ( [bool] ( Get-Tpm -ErrorAction SilentlyContinue ).TpmReady ) 'TPM is ready.' 'TPM is not ready. Turn on "AMD CPU fTPM" in the BIOS (FACEIT needs it).'
    Format-Check ( [bool] ( Get-CimInstance -ClassName Win32_VideoController | Where-Object { $_.Name -match 'RX 9070' } ) ) 'AMD driver is installed.' 'The RX 9070 XT driver is missing. Install it from amd.com.'
    Format-Check ( [bool] $activated ) 'Windows is activated.' 'Windows is not activated. Enter your key in Settings > System > Activation.'
  ) | Set-Content -LiteralPath $Checks;
  return;
}

# ---------------------------------------------------------------------------------------------
# User part
# ---------------------------------------------------------------------------------------------
if( -not ( Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue ) ) {
  Write-Warning 'winget is not ready yet. Open Microsoft Store > Downloads, update "App Installer", then run this again.';
  return;
}

Write-Step '1/5 Latest files';
$Src = $PSScriptRoot;
if( Test-Path -LiteralPath "$Repo\.git" ) {
  $before = ( Get-FileHash -LiteralPath "$Repo\windows\setup.ps1" ).Hash;
  git.exe -C $Repo pull --ff-only;
  $Src = "$Repo\windows";
  # This script changed: start the new version instead.
  if( ( Get-FileHash -LiteralPath "$Src\setup.ps1" ).Hash -ne $before ) {
    & "$Src\setup.ps1";
    return;
  }
} else {
  Write-Host '   No repo copy yet, using the files next to this script.';
}

Write-Step '2/5 First-time app settings';
foreach( $name in $Seeds.Keys ) {
  $target = $Seeds[ $name ];
  if( Test-Path -LiteralPath $target ) { Write-Host "   Kept: $target"; continue; }
  New-Item -Path ( Split-Path -Path $target -Parent ) -ItemType Directory -Force | Out-Null;
  Copy-Item -LiteralPath "$Src\config\$name" -Destination $target;
  Write-Host "   Added: $target";
}

Write-Step '3/5 Apps and Windows settings (confirm the administrator prompt)';
Remove-Item -LiteralPath $Checks -ErrorAction SilentlyContinue;
try {
  Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -ErrorAction Stop `
    -ArgumentList ( '-NoProfile -ExecutionPolicy Bypass -File "{0}\setup.ps1" -Admin' -f $Src );
} catch {
  Write-Warning "The administrator part did not run: $( $_.Exception.Message )";
}
Update-SessionPath;

Write-Step '4/5 Repo, config files, desktop';
if( -not ( Test-Path -LiteralPath "$Repo\.git" ) ) {
  if( -not ( Get-Command -Name 'git.exe' -ErrorAction SilentlyContinue ) ) {
    Write-Warning 'Git is not installed yet. Run START-HERE.cmd again.';
    return;
  }
  git.exe clone $RepoUrl $Repo;
}
$Src = "$Repo\windows";

# Links: a real file in the way is kept as .bak first.
foreach( $name in $Links.Keys ) {
  $target = $Links[ $name ];
  $source = "$Src\config\$name";
  $item = Get-Item -LiteralPath $target -Force -ErrorAction SilentlyContinue;
  if( $item -and $item.LinkType -eq 'SymbolicLink' -and $item.Target -eq $source ) { Write-Host "   OK: $target"; continue; }
  if( $item ) { Move-Item -LiteralPath $target -Destination ( '{0}.{1:yyyyMMdd-HHmmss}.bak' -f $target, [datetime]::Now ) -Force; }
  New-Item -Path ( Split-Path -Path $target -Parent ) -ItemType Directory -Force | Out-Null;
  # mklink works without administrator rights once developer mode is on.
  cmd.exe /c mklink "$target" "$source" | Out-Null;
  if( $LASTEXITCODE -eq 0 ) { Write-Host "   Linked: $target"; } else { Write-Warning "Could not link $target"; }
}

# GlazeWM starts at sign-in. Turn it off in Task Manager > Startup apps.
$glazewm = "$env:ProgramFiles\glzr.io\GlazeWM\glazewm.exe";
if( Test-Path -LiteralPath $glazewm ) {
  $link = ( New-Object -ComObject 'WScript.Shell' ).CreateShortcut( ( Join-Path -Path ( [Environment]::GetFolderPath( 'Startup' ) ) -ChildPath 'GlazeWM.lnk' ) );
  $link.TargetPath = $glazewm;
  $link.Arguments = 'start';
  $link.Save();
}

# Wallpaper: pure black on the main OLED screen, the picture on the second screen.
try {
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class LookWallpaper {
  [StructLayout(LayoutKind.Sequential)]
  public struct Rect { public int Left, Top, Right, Bottom; }

  [ComImport, Guid("B92B56A9-8B55-4E14-9A89-0199BBB6F93B"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
  interface IDesktopWallpaper {
    void SetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitor, [MarshalAs(UnmanagedType.LPWStr)] string file);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetWallpaper([MarshalAs(UnmanagedType.LPWStr)] string monitor);
    [return: MarshalAs(UnmanagedType.LPWStr)] string GetMonitorDevicePathAt(uint index);
    uint GetMonitorDevicePathCount();
    Rect GetMonitorRECT([MarshalAs(UnmanagedType.LPWStr)] string monitor);
    void SetBackgroundColor(uint color);
    uint GetBackgroundColor();
    void SetPosition(int position);
  }

  [ComImport, Guid("C2CF3110-460E-4fc1-B9D0-8A1C0C9CC4BD")]
  class DesktopWallpaper { }

  // The main screen always starts at 0,0.
  public static void Apply(string picture, string black) {
    var desktop = (IDesktopWallpaper) new DesktopWallpaper();
    desktop.SetBackgroundColor(0);
    desktop.SetPosition(4);
    for (uint i = 0; i < desktop.GetMonitorDevicePathCount(); i++) {
      string monitor = desktop.GetMonitorDevicePathAt(i);
      Rect r;
      try { r = desktop.GetMonitorRECT(monitor); } catch { continue; }
      desktop.SetWallpaper(monitor, r.Left == 0 && r.Top == 0 ? black : picture);
    }
  }
}
'@;
  [LookWallpaper]::Apply( "$Src\look\wallpaper.png", "$Src\look\black.png" );
} catch {
  Write-Warning "The wallpaper was not set: $( $_.Exception.Message )";
}

# Git: your name and the private GitHub e-mail, Windows' own SSH so the agent works.
$git = [ordered] @{
  'user.name'            = 'Nikita Krivoshei';
  'user.email'           = '69799139+itkrivoshei@users.noreply.github.com';
  'init.defaultBranch'   = 'main';
  'core.autocrlf'        = 'input';
  'core.longpaths'       = 'true';
  'core.sshCommand'      = 'C:/Windows/System32/OpenSSH/ssh.exe';
  'fetch.prune'          = 'true';
  'push.autoSetupRemote' = 'true';
};
foreach( $name in $git.Keys ) { git.exe config --global $name $git[ $name ]; }

# SSH: "ssh lab" reaches the laptop over Tailscale. The key gets a passphrase you choose.
$ssh = "$HOME\.ssh";
New-Item -Path $ssh -ItemType Directory -Force | Out-Null;
if( -not ( Test-Path -LiteralPath "$ssh\id_ed25519" ) ) {
  Write-Host '   Choose a passphrase for your new SSH key. Windows asks for it only once.';
  ssh-keygen.exe -t ed25519 -f "$ssh\id_ed25519" -C "$env:USERNAME@$env:COMPUTERNAME";
  ssh-add.exe "$ssh\id_ed25519";
}
$config = "$ssh\config";
$known = if( Test-Path -LiteralPath $config ) { Get-Content -LiteralPath $config -Raw } else { '' };
if( $known -notmatch '(?m)^Host lab\s*$' ) {
  Add-Content -LiteralPath $config -Value "`nHost lab`n  HostName $LabHost`n  User $LabUser`n  IdentityFile ~/.ssh/id_ed25519`n  ServerAliveInterval 30";
}

Write-Step '5/5 Check list';
Update-SessionPath;
$lines = [System.Collections.Generic.List[string]]::new();
foreach( $tool in 'pwsh', 'git', 'code', 'starship', 'claude', 'codex', 'tailscale' ) {
  $lines.Add( ( Format-Check ( [bool] ( Get-Command -Name $tool -ErrorAction SilentlyContinue ) ) $tool "$tool is missing. Open a new terminal, or run START-HERE again." ) );
}
$tailscaleUp = $false;
if( Get-Command -Name 'tailscale' -ErrorAction SilentlyContinue ) { tailscale.exe status *> $null; $tailscaleUp = $LASTEXITCODE -eq 0; }
$lines.Add( ( Format-Check $tailscaleUp 'Tailscale is connected.' 'Tailscale: sign in from the tray icon.' ) );
if( Test-Path -LiteralPath $Checks ) { $lines.AddRange( [string[]] ( Get-Content -LiteralPath $Checks ) ); }
foreach( $line in $lines ) {
  if( $line -like 'TODO*' ) { Write-Host $line -ForegroundColor Yellow; } else { Write-Host $line; }
}

if( Test-Path -LiteralPath "$ssh\id_ed25519.pub" ) {
  Write-Host "`nPublic SSH key. Add it to ~/.ssh/authorized_keys on the lab once:";
  Get-Content -LiteralPath "$ssh\id_ed25519.pub";
}
Write-Host "`nDone. Sign out and in once after the first run.";
