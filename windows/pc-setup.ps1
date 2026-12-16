<#
  pc-setup.ps1 - installs and configures your apps on the new PC. Windows works without it.

  First: finish Windows Update, install the AMD driver, restart.
  Then:  double-click START-HERE.cmd on the USB stick. It shows the full list and asks before it starts.

  It asks for administrator rights once. It is safe to run again: installed apps are skipped,
  and settings files that already exist are backed up or left alone.
#>
[CmdletBinding()]
param(
  [switch] $NoLook,
  [switch] $AdminPart,          # used by the script itself
  [string] $ReportFile          # used by the script itself
)

$ErrorActionPreference = 'Continue';

# ---------------------------------------------------------------------------------------------
# WHAT GETS INSTALLED. Put a # in front of a line to leave that app out.
# ---------------------------------------------------------------------------------------------
$Apps = [ordered] @{
  'Mozilla.Firefox'            = 'Firefox, with uBlock Origin and without sponsored content';
  'Microsoft.VisualStudioCode' = 'VS Code, black theme, with the Claude Code, Codex and Remote SSH extensions';
  'Telegram.TelegramDesktop'   = 'Telegram';
  'Obsidian.Obsidian'          = 'Obsidian';
  'OpenAI.ChatGPT'             = 'ChatGPT app';
  'Anthropic.Claude'           = 'Claude app';
  'Valve.Steam'                = 'Steam';
};
$Console = [ordered] @{
  'Git.Git'                      = 'Git: version control, VS Code and Claude Code use it';
  'Microsoft.PowerShell'         = 'PowerShell 7: the current version, Windows only brings the old 5.1';
  'DEVCOM.JetBrainsMonoNerdFont' = 'JetBrains Mono: the font for VS Code, console and bar';
  'Starship.Starship'            = 'Starship: shows folder and git branch in the console';
  'OpenAI.Codex'                 = 'Codex: ChatGPT in the console';
};
$Desktop = [ordered] @{
  'glzr-io.glazewm'             = 'GlazeWM: arranges windows side by side';
  'AmN.yasb'                    = 'YASB: the bar at the top';
  'Flow-Launcher.Flow-Launcher' = 'Flow Launcher: Alt+Space opens apps and files';
};
# Not installed. Remove the # if you want one; the console settings already support them.
$Extras = [ordered] @{
  # 'Fastfetch-cli.Fastfetch' = 'system summary in a new console';
  # 'eza-community.eza'       = 'file list with icons';
  # 'ajeetdsouza.zoxide'      = 'jump to folders with "z name"';
  # 'junegunn.fzf'            = 'search the command history with Ctrl+R';
  # 'JesseDuffield.lazygit'   = 'git in a console window';
  # 'OpenJS.NodeJS.LTS'       = 'Node.js for JavaScript projects';
  # 'astral-sh.uv'            = 'Python and its packages';
};

# These install for the whole PC and need administrator rights.
$ForWholePC = 'Mozilla.Firefox', 'Valve.Steam', 'Microsoft.PowerShell', 'DEVCOM.JetBrainsMonoNerdFont', 'Starship.Starship';

# Windows apps you do not want. The installation removes them; this catches any that an update brought back.
$Unwanted = 'Microsoft.GamingApp', 'Microsoft.XboxGamingOverlay', 'Microsoft.XboxGameOverlay', 'Microsoft.Xbox.TCUI',
  'Microsoft.XboxIdentityProvider', 'Microsoft.XboxSpeechToTextOverlay', 'Microsoft.WindowsCalculator', 'Microsoft.Copilot',
  'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.GetHelp', 'Microsoft.Getstarted',
  'Microsoft.MicrosoftOfficeHub', 'Microsoft.M365Companions', 'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MicrosoftStickyNotes',
  'Microsoft.OutlookForWindows', 'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos', 'Microsoft.Windows.DevHome', 'Microsoft.WindowsAlarms',
  'Microsoft.WindowsCamera', 'Microsoft.WindowsFeedbackHub', 'Microsoft.WindowsSoundRecorder', 'Microsoft.YourPhone', 'Microsoft.StartExperiencesApp',
  'Microsoft.WidgetsPlatformRuntime', 'MicrosoftWindows.Client.WebExperience', 'MicrosoftWindows.CrossDevice', 'MicrosoftCorporationII.QuickAssist',
  'MicrosoftCorporationII.MicrosoftFamily', 'MicrosoftCorporationII.Windows365', 'MSTeams', 'Clipchamp.Clipchamp', '7EE7776C.LinkedInforWindows';

# Which screens get the wallpaper: 'second' keeps the main OLED screen pure black, 'both' uses it everywhere.
$WallpaperOn = 'second';

$Look = Join-Path -Path $PSScriptRoot -ChildPath 'look';
if( -not $NoLook -and -not ( Test-Path -LiteralPath "$Look\glazewm\config.yaml" ) ) {
  Write-Warning 'The "look" folder is not next to this script, so the desktop look is left out.';
  $NoLook = $true;
}

function Write-Step( [string] $Text ) {
  Write-Host "`n== $Text" -ForegroundColor Magenta;
}

function Install-Tool( [string] $Id, [string[]] $Extra = @() ) {
  winget.exe list --id $Id --exact --accept-source-agreements *> $null;
  if( $LASTEXITCODE -eq 0 ) {
    Write-Host "   $Id is already installed.";
    return;
  }
  Write-Host "   Installing $Id ...";
  winget.exe install --id $Id --exact --source winget --silent --accept-source-agreements --accept-package-agreements @Extra;
  if( $LASTEXITCODE -ne 0 ) {
    Write-Warning "$Id was not installed (winget code $LASTEXITCODE). Run the script again later.";
  }
}

function Update-SessionPath {
  $env:Path = @(
    [Environment]::GetEnvironmentVariable( 'Path', 'Machine' );
    [Environment]::GetEnvironmentVariable( 'Path', 'User' );
    "$env:USERPROFILE\.local\bin";
  ) -join ';';
}

# Keeps a copy of an existing file. With -Marker, a file that this script already wrote is left alone,
# so your own later changes survive another run.
function Write-TextFile( [string] $Path, [string] $Content, [string] $Marker ) {
  if( $Marker -and ( Test-Path -LiteralPath $Path ) -and ( [System.IO.File]::ReadAllText( $Path ) ).Contains( $Marker ) ) {
    Write-Host "   Already set up, left as it is: $Path";
    return;
  }
  $folder = Split-Path -Path $Path -Parent;
  if( -not ( Test-Path -LiteralPath $folder ) ) {
    New-Item -Path $folder -ItemType Directory -Force | Out-Null;
  }
  if( Test-Path -LiteralPath $Path ) {
    Copy-Item -LiteralPath $Path -Destination ( '{0}.{1:yyyyMMdd-HHmmss}.bak' -f $Path, [datetime]::Now );
  }
  [System.IO.File]::WriteAllText( $Path, $Content, [System.Text.UTF8Encoding]::new( $false ) );
}

# Copies a settings file from the "look" folder, unless you already have one.
function Copy-LookFile( [string] $From, [string] $To ) {
  if( Test-Path -LiteralPath $To ) {
    Write-Host "   Already set up, left as it is: $To";
    return;
  }
  New-Item -Path ( Split-Path -Path $To -Parent ) -ItemType Directory -Force | Out-Null;
  Copy-Item -LiteralPath ( Join-Path -Path $Look -ChildPath $From ) -Destination $To;
}

# ---------------------------------------------------------------------------------------------
# Part that needs administrator rights. The script starts this part itself.
# ---------------------------------------------------------------------------------------------
if( $AdminPart ) {
  $report = [System.Collections.Generic.List[string]]::new();

  Write-Step 'Apps for the whole PC';
  if( $Console.Contains( 'Git.Git' ) ) { Install-Tool 'Git.Git' @( '--scope', 'machine' ); }
  foreach( $id in $ForWholePC ) {
    if( $Apps.Contains( $id ) -or $Console.Contains( $id ) ) { Install-Tool $id; }
  }
  if( -not $NoLook ) {
    if( $Desktop.Contains( 'glzr-io.glazewm' ) ) { Install-Tool 'glzr-io.glazewm'; }
    if( $Desktop.Contains( 'AmN.yasb' ) ) {
      # YASB 3 cannot read the settings files of version 2.
      Install-Tool 'AmN.yasb' @( '--version', '2.0.9' );
      winget.exe pin add --id AmN.yasb --exact --version '2.*' --accept-source-agreements *> $null;
    }
  }

  if( $Apps.Contains( 'Mozilla.Firefox' ) ) {
    Write-Step 'Firefox settings';
    # These are Firefox policies. Firefox shows "managed by your organization" because of them; that is you.
    $firefox = 'HKLM:\SOFTWARE\Policies\Mozilla\Firefox';
    $switches = @{
      "$firefox"                = @{ DisableTelemetry = 1; DisableFirefoxStudies = 1; NoDefaultBookmarks = 1 };
      "$firefox\FirefoxHome"    = @{ SponsoredTopSites = 0; SponsoredPocket = 0; SponsoredStories = 0; Pocket = 0; Stories = 0; Highlights = 0 };
      "$firefox\FirefoxSuggest" = @{ SponsoredSuggestions = 0; ImproveSuggest = 0 };
      "$firefox\UserMessaging"  = @{ ExtensionRecommendations = 0; FeatureRecommendations = 0; SkipOnboarding = 1; MoreFromMozilla = 0 };
    };
    foreach( $path in ( $switches.Keys | Sort-Object ) ) {
      New-Item -Path $path -Force | Out-Null;
      foreach( $name in $switches[ $path ].Keys ) {
        New-ItemProperty -LiteralPath $path -Name $name -PropertyType DWord -Value $switches[ $path ][ $name ] -Force | Out-Null;
      }
    }
    # uBlock Origin blocks ads. You can turn it off in Firefox.
    $ublock = '{ "uBlock0@raymondhill.net": { "installation_mode": "normal_installed", "default_area": "navbar", "install_url": "https://addons.mozilla.org/firefox/downloads/latest/ublock-origin/latest.xpi" } }';
    New-ItemProperty -LiteralPath $firefox -Name 'ExtensionSettings' -PropertyType MultiString -Value @( $ublock ) -Force | Out-Null;
  }

  Write-Step 'Windows apps that came back';
  $returned = @( Get-AppxPackage -AllUsers | Where-Object { $_.Name -in $Unwanted } );
  foreach( $package in $returned ) {
    Write-Host "   Removing $( $package.Name )";
    Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction SilentlyContinue;
  }
  Get-AppxProvisionedPackage -Online | Where-Object { $_.DisplayName -in $Unwanted } |
    Remove-AppxProvisionedPackage -Online -AllUsers -ErrorAction SilentlyContinue | Out-Null;
  $left = @( Get-AppxPackage -AllUsers | Where-Object { $_.Name -in $Unwanted } | ForEach-Object { $_.Name } | Select-Object -Unique );
  $report.Add( $( if( $left.Count ) { "INFO  Still there: $( $left -join ', ' ). Uninstall them in Settings > Apps." } else { 'OK    No unwanted Windows apps left.' } ) );

  Write-Step 'SSH key agent';
  # The agent remembers your SSH key after you unlock it once.
  Set-Service -Name 'ssh-agent' -StartupType Automatic;
  Start-Service -Name 'ssh-agent';

  Write-Step 'Sign-in after sleep';
  # You still sign in after a restart.
  $answer = Read-Host -Prompt '   Skip the PIN when the PC wakes up? Anyone at your desk could then use it (y/N)';
  if( $answer -match '^[Yy]' ) {
    powercfg.exe /setacvalueindex SCHEME_CURRENT SUB_NONE CONSOLELOCK 0;
    powercfg.exe /setactive SCHEME_CURRENT;
    $report.Add( 'OK    No PIN after sleep. Undo: Settings > Accounts > Sign-in options.' );
  }

  Write-Step 'Windows activation';
  # The key is typed here and not stored in any file.
  function Test-Activated {
    [bool] ( Get-CimInstance -ClassName SoftwareLicensingProduct -Filter "ApplicationID='55c92734-d682-4d71-983e-d6ec3f16059f' AND PartialProductKey IS NOT NULL" | Where-Object { $_.LicenseStatus -eq 1 } );
  }
  if( -not ( Test-Activated ) ) {
    $productKey = ( Read-Host -Prompt '   Windows 11 Pro product key (Enter to skip)' ).Trim();
    if( $productKey -match '^([A-Za-z0-9]{5}-){4}[A-Za-z0-9]{5}$' ) {
      cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /ipk $productKey;
      cscript.exe //nologo "$env:SystemRoot\System32\slmgr.vbs" /ato;
    } elseif( $productKey ) {
      Write-Warning 'That is not a 25-character key in the form XXXXX-XXXXX-XXXXX-XXXXX-XXXXX.';
    }
  }
  $report.Add( $( if( Test-Activated ) { 'OK    Windows is activated.' } else { 'TODO  Windows is not activated. Enter your key in Settings > System > Activation.' } ) );

  Write-Step 'Checking the hardware setup';
  $rated = 6000;
  $speeds = @( Get-CimInstance -ClassName Win32_PhysicalMemory | ForEach-Object { $_.ConfiguredClockSpeed } );
  if( $speeds.Count -and ( $speeds | Measure-Object -Minimum ).Minimum -ge $rated ) {
    $report.Add( "OK    Memory runs at $($speeds[0]) MT/s (EXPO is on)." );
  } else {
    $report.Add( "TODO  Memory runs at $($speeds -join '/') MT/s instead of $rated. Turn on EXPO in the BIOS." );
  }

  $secureBoot = $false;
  try { $secureBoot = Confirm-SecureBootUEFI -ErrorAction Stop; } catch { }
  $report.Add( $( if( $secureBoot ) { 'OK    Secure Boot is on.' } else { 'TODO  Secure Boot is off. Turn it on in the BIOS (FACEIT needs it).' } ) );

  $tpm = Get-Tpm -ErrorAction SilentlyContinue;
  $report.Add( $( if( $tpm.TpmReady ) { 'OK    TPM is ready.' } else { 'TODO  TPM is not ready. Turn on "AMD CPU fTPM" in the BIOS (FACEIT needs it).' } ) );

  $region = ( Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Control Panel\DeviceRegion' -ErrorAction SilentlyContinue ).DeviceRegion;
  $report.Add( $( if( $region -eq 94 ) { 'OK    Device setup region is Germany. Edge can be uninstalled in Settings > Apps.' } else { "INFO  Device setup region is $region, not 94 (Germany). Edge may have no Uninstall button." } ) );

  # Windows Update can replace the Radeon driver with an older one. Block driver updates from
  # Windows Update, but only when every device already has a working driver.
  $broken = @( Get-PnpDevice -PresentOnly -ErrorAction SilentlyContinue | Where-Object { $_.Problem -eq 'CM_PROB_FAILED_INSTALL' -or $_.Problem -eq 'CM_PROB_NOT_CONFIGURED' } );
  $radeon = @( Get-CimInstance -ClassName Win32_VideoController | Where-Object { $_.Name -match 'RX 9070' } );
  if( $radeon.Count -eq 0 ) {
    $report.Add( 'TODO  The RX 9070 XT driver is missing. Install it from amd.com, then run this script again.' );
  } elseif( $broken.Count -gt 0 ) {
    $report.Add( "TODO  No driver for: $( ( $broken | ForEach-Object { if( $_.FriendlyName ) { $_.FriendlyName } else { $_.InstanceId } } ) -join '; ' ). Install it, then run this script again." );
  } else {
    reg.exe add 'HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' /v ExcludeWUDriversInQualityUpdate /t REG_DWORD /d 1 /f | Out-Null;
    $report.Add( 'OK    Windows Update will no longer change drivers. Update them from amd.com and gigabyte.com.' );
    $report.Add( '      Undo (as administrator): reg delete HKLM\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate /v ExcludeWUDriversInQualityUpdate /f' );
  }

  [System.IO.File]::WriteAllLines( $ReportFile, $report );
  return;
}

# ---------------------------------------------------------------------------------------------
# Start: show the list, ask, then install
# ---------------------------------------------------------------------------------------------
if( -not ( Get-Command -Name 'winget.exe' -ErrorAction SilentlyContinue ) ) {
  Write-Warning 'winget is not ready yet. Open Microsoft Store > Downloads, update "App Installer", then run this script again.';
  return;
}

# Updates and drivers come first: a half-updated Windows makes installers fail.
try {
  Write-Host 'Checking Windows Update ...';
  $searcher = ( New-Object -ComObject 'Microsoft.Update.Session' ).CreateUpdateSearcher();
  $waiting = $searcher.Search( 'IsInstalled=0 and IsHidden=0' ).Updates.Count;
  if( $waiting -gt 0 ) {
    Write-Host "Windows Update still has $waiting update(s). Install them first, restart, then start this again." -ForegroundColor Yellow;
    Start-Process -FilePath 'ms-settings:windowsupdate';
    if( ( Read-Host -Prompt 'Continue anyway? (y/N)' ) -notmatch '^[Yy]' ) { return; }
  }
} catch {
  Write-Host 'Windows Update could not be checked. Make sure that it is finished.' -ForegroundColor Yellow;
}

Write-Host "`nYour apps" -ForegroundColor Magenta;
foreach( $text in $Apps.Values ) { Write-Host "  $text"; }
Write-Host "`nFor the console" -ForegroundColor Magenta;
foreach( $text in @( $Console.Values ) + 'Claude Code: Claude in the console' + @( $Extras.Values ) ) { Write-Host "  $text"; }
if( -not $NoLook ) {
  Write-Host "`nThe tiling desktop (optional)" -ForegroundColor Magenta;
  foreach( $text in $Desktop.Values ) { Write-Host "  $text"; }
  if( ( Read-Host -Prompt "`nInstall the tiling desktop too? (Y/n)" ) -match '^[Nn]' ) { $NoLook = $true; }
}
if( ( Read-Host -Prompt "`nStart now? (Y/n)" ) -match '^[Nn]' ) { return; }

$ReportFile = Join-Path -Path $env:TEMP -ChildPath 'pc-setup-report.txt';
Remove-Item -LiteralPath $ReportFile -ErrorAction SilentlyContinue;

Write-Step 'Administrator part (a second window opens, please confirm the prompt)';
$arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}" -AdminPart -ReportFile "{1}"' -f $PSCommandPath, $ReportFile;
if( $NoLook ) { $arguments += ' -NoLook'; }
try {
  Start-Process -FilePath 'powershell.exe' -ArgumentList $arguments -Verb RunAs -Wait -ErrorAction Stop;
} catch {
  Write-Warning "The administrator part did not run: $($_.Exception.Message)";
}
Update-SessionPath;

Write-Step 'Your apps';
foreach( $id in @( $Apps.Keys ) + @( $Console.Keys ) + @( $Extras.Keys ) ) {
  switch( $id ) {
    { $_ -eq 'Git.Git' -or $_ -in $ForWholePC } { break; }   # done in the administrator part
    { $_ -in 'Microsoft.VisualStudioCode', 'Obsidian.Obsidian' } { Install-Tool $id @( '--scope', 'user' ); break; }
    'Telegram.TelegramDesktop' { Install-Tool $id @( '--installer-type', 'inno' ); break; }
    default { Install-Tool $id; }
  }
}

Write-Step 'Claude Code (official installer, updates itself)';
if( Get-Command -Name 'claude' -ErrorAction SilentlyContinue ) {
  Write-Host '   Claude Code is already installed.';
} else {
  Invoke-RestMethod -Uri 'https://claude.ai/install.ps1' | Invoke-Expression;
}

Update-SessionPath;

# The Claude Code installer may leave its folder out of PATH.
$claudeBin = "$env:USERPROFILE\.local\bin";
$userPath = [Environment]::GetEnvironmentVariable( 'Path', 'User' );
if( ( Test-Path -LiteralPath "$claudeBin\claude.exe" ) -and ( $userPath -split ';' ) -notcontains $claudeBin ) {
  [Environment]::SetEnvironmentVariable( 'Path', "$userPath;$claudeBin".TrimStart( ';' ), 'User' );
}

# ---------------------------------------------------------------------------------------------
# Git and SSH
# ---------------------------------------------------------------------------------------------
Write-Step 'Git';
if( Get-Command -Name 'git.exe' -ErrorAction SilentlyContinue ) {
  $defaults = [ordered] @{
    'init.defaultBranch' = 'main';
    'core.autocrlf'      = 'input';
    'core.longpaths'     = 'true';
    'core.sshCommand'    = 'C:/Windows/System32/OpenSSH/ssh.exe';
    'fetch.prune'        = 'true';
    'push.autoSetupRemote' = 'true';
  };
  foreach( $name in $defaults.Keys ) {
    if( -not ( git.exe config --global --get $name ) ) {
      git.exe config --global $name $defaults[ $name ];
    }
  }
  foreach( $name in 'user.name', 'user.email' ) {
    if( -not ( git.exe config --global --get $name ) ) {
      $value = Read-Host -Prompt "   Git $name (Enter to skip)";
      if( $value ) { git.exe config --global $name $value; }
    }
  }
} else {
  Write-Warning 'Git is missing. Run the script again.';
}

Write-Step 'Your server laptop';
$ssh = "$env:USERPROFILE\.ssh";
$key = "$ssh\id_ed25519";
$LabHost = ( Read-Host -Prompt '   IP address of the laptop, so that "ssh lab" connects to it (Enter to skip)' ).Trim();
if( $LabHost ) {
  $LabUser = ( Read-Host -Prompt '   Your user name on the laptop' ).Trim();
  New-Item -Path $ssh -ItemType Directory -Force | Out-Null;
  if( -not ( Test-Path -LiteralPath $key ) ) {
    Write-Host '   Choose a passphrase for your SSH key. Windows asks for it only once.';
    ssh-keygen.exe -t ed25519 -f $key -C "$env:USERNAME@$env:COMPUTERNAME";
    ssh-add.exe $key;
  }
  $config = "$ssh\config";
  $known = if( Test-Path -LiteralPath $config ) { Get-Content -LiteralPath $config -Raw } else { '' };
  if( $known -notmatch '(?m)^Host lab\s*$' ) {
    $entry = "Host lab`n  HostName $LabHost`n  User $LabUser`n  IdentityFile ~/.ssh/id_ed25519`n  ServerAliveInterval 30`n";
    Write-TextFile -Path $config -Content ( $( if( $known ) { $known.TrimEnd() + "`n`n" } else { '' } ) + $entry );
  }
}

# ---------------------------------------------------------------------------------------------
# PowerShell 7 profile and prompt
# ---------------------------------------------------------------------------------------------
Write-Step 'PowerShell 7 profile';
$profileFile = Join-Path -Path ( [Environment]::GetFolderPath( 'MyDocuments' ) ) -ChildPath 'PowerShell\Microsoft.PowerShell_profile.ps1';
Write-TextFile -Path $profileFile -Marker 'AI agents and scripts get a plain' -Content @'
# UTF-8 everywhere: Russian text and tool output stay readable.
[Console]::InputEncoding = [Console]::OutputEncoding = $OutputEncoding = [System.Text.UTF8Encoding]::new( $false )

# AI agents and scripts get a plain, fast shell without prompt and key bindings.
if( $env:CLAUDECODE -or [Console]::IsOutputRedirected -or [Console]::IsInputRedirected ) { return }

Set-PSReadLineOption -PredictionSource History -PredictionViewStyle ListView -HistoryNoDuplicates -BellStyle None
Set-PSReadLineOption -Colors @{ Command = '#89B4FA'; Parameter = '#A6ADC8'; String = '#A6E3A1'; InlinePrediction = '#6C7086'; ListPredictionSelected = "`e[48;2;49;50;68m" }
Set-PSReadLineKeyHandler -Key Tab -Function MenuComplete
Set-PSReadLineKeyHandler -Key Ctrl+d -Function DeleteCharOrExit

# Ctrl+R: search the command history with fzf.
if( Get-Command -Name fzf -ErrorAction Ignore ) {
  Set-PSReadLineKeyHandler -Key Ctrl+r -ScriptBlock {
    $line = [System.IO.File]::ReadAllLines( ( Get-PSReadLineOption ).HistorySavePath ) | Select-Object -Unique | fzf --tac --no-sort --height 40%
    [Microsoft.PowerShell.PSConsoleReadLine]::InvokePrompt()
    if( $line ) {
      [Microsoft.PowerShell.PSConsoleReadLine]::RevertLine()
      [Microsoft.PowerShell.PSConsoleReadLine]::Insert( $line )
    }
  }
}

# Colors: Catppuccin Mocha.
$env:FZF_DEFAULT_OPTS = '--layout=reverse --border=rounded --color=bg+:#313244,bg:-1,spinner:#f5e0dc,hl:#f38ba8,fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc,marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8,border:#45475a'
$env:BAT_THEME = 'Catppuccin Mocha'

# Short commands: ls, ll and lt show icons, lg opens lazygit, "z name" jumps to a folder you used before.
if( Get-Command -Name eza -ErrorAction Ignore ) {
  Remove-Item -Path Alias:ls -ErrorAction Ignore
  function ls { eza --icons --group-directories-first @args }
  function ll { eza --icons --group-directories-first --long --git @args }
  function lt { eza --icons --group-directories-first --tree --level 2 @args }
}
if( Get-Command -Name lazygit -ErrorAction Ignore ) { Set-Alias -Name lg -Value lazygit }

if( Get-Command -Name starship -ErrorAction Ignore ) {
  Invoke-Expression ( & starship init powershell )
}
if( Get-Command -Name zoxide -ErrorAction Ignore ) {
  Invoke-Expression ( & { zoxide init powershell | Out-String } )
}

# The system summary in a new console, if you installed Fastfetch.
if( Get-Command -Name fastfetch -ErrorAction Ignore ) { fastfetch }
'@;

$starship = "$env:USERPROFILE\.config\starship.toml";
if( -not ( Test-Path -LiteralPath $starship ) ) {
  Write-TextFile -Path $starship -Content @'
# Two-line prompt: folder, git state and run time above, cursor below.
add_newline = true
format = "$hostname$directory$git_branch$git_status$python$nodejs$cmd_duration$line_break$character"

[directory]
style = "bold #b4befe"
truncation_length = 4

[git_branch]
symbol = "\uf418 "
format = "[$symbol$branch]($style) "
style = "#cba6f7"

[git_status]
style = "#f9e2af"

[python]
format = "[py $version]($style) "
style = "#9399b2"

[nodejs]
format = "[node $version]($style) "
style = "#9399b2"

[cmd_duration]
min_time = 2000
format = "[$duration]($style) "
style = "#9399b2"

[character]
success_symbol = "[\u276f](bold #b4befe)"
error_symbol = "[\u276f](bold #f38ba8)"
'@;
}

# ---------------------------------------------------------------------------------------------
# Windows Terminal: pure black for OLED, PowerShell 7 as default
# ---------------------------------------------------------------------------------------------
Write-Step 'Windows Terminal';
$terminal = "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json";
Write-TextFile -Path $terminal -Marker 'Catppuccin Black' -Content @'
{
  "$schema": "https://aka.ms/terminal-profiles-schema",
  "defaultProfile": "{6b69d600-0000-4000-8000-000000000007}",
  "disabledProfileSources": [ "Windows.Terminal.Azure", "Windows.Terminal.PowershellCore" ],
  "theme": "Black",
  "copyFormatting": "none",
  "warning.multiLinePaste": true,
  "keybindings": [
    { "keys": "ctrl+shift+enter", "id": "Terminal.DuplicatePaneAuto" },
    { "keys": "ctrl+shift+left", "id": "Terminal.PrevTab" },
    { "keys": "ctrl+shift+right", "id": "Terminal.NextTab" }
  ],
  "profiles": {
    "defaults": {
      "colorScheme": "Catppuccin Black",
      "font": { "face": "JetBrainsMono Nerd Font", "size": 11 },
      "antialiasingMode": "grayscale",
      "useAcrylic": false,
      "opacity": 100,
      "padding": "14",
      "scrollbarState": "hidden",
      "cursorShape": "bar",
      "bellStyle": "taskbar",
      "historySize": 50000
    },
    "list": [
      {
        "guid": "{6b69d600-0000-4000-8000-000000000007}",
        "name": "PowerShell 7",
        "commandline": "pwsh.exe -NoLogo",
        "startingDirectory": "%USERPROFILE%"
      },
      {
        "guid": "{61c54bbd-c2c6-5271-96e7-009a87ff44bf}",
        "name": "Windows PowerShell",
        "commandline": "%SystemRoot%\\System32\\WindowsPowerShell\\v1.0\\powershell.exe"
      },
      {
        "guid": "{0caa0dad-35be-5f56-a8ff-afceeeaa6101}",
        "name": "Command Prompt",
        "commandline": "%SystemRoot%\\System32\\cmd.exe"
      }
    ]
  },
  "schemes": [
    {
      "name": "Catppuccin Black",
      "background": "#000000",
      "foreground": "#CDD6F4",
      "cursorColor": "#F5E0DC",
      "selectionBackground": "#45475A",
      "black": "#45475A",
      "red": "#F38BA8",
      "green": "#A6E3A1",
      "yellow": "#F9E2AF",
      "blue": "#89B4FA",
      "purple": "#F5C2E7",
      "cyan": "#94E2D5",
      "white": "#BAC2DE",
      "brightBlack": "#6C7086",
      "brightRed": "#F38BA8",
      "brightGreen": "#A6E3A1",
      "brightYellow": "#F9E2AF",
      "brightBlue": "#89B4FA",
      "brightPurple": "#F5C2E7",
      "brightCyan": "#94E2D5",
      "brightWhite": "#CDD6F4"
    }
  ],
  "themes": [
    {
      "name": "Black",
      "window": { "applicationTheme": "dark", "useMica": false },
      "tab": { "background": "#11111BFF", "unfocusedBackground": "#000000FF", "showCloseButton": "hover" },
      "tabRow": { "background": "#000000FF", "unfocusedBackground": "#000000FF" }
    }
  ]
}
'@;

# ---------------------------------------------------------------------------------------------
# VS Code
# ---------------------------------------------------------------------------------------------
$code = "$env:LOCALAPPDATA\Programs\Microsoft VS Code\bin\code.cmd";
if( Test-Path -LiteralPath $code ) {
  Write-Step 'VS Code settings and extensions';
  foreach( $extension in 'Catppuccin.catppuccin-vsc', 'Catppuccin.catppuccin-vsc-icons', 'anthropic.claude-code', 'openai.chatgpt', 'ms-vscode-remote.remote-ssh' ) {
    & $code --install-extension $extension | Out-Null;
    if( $LASTEXITCODE -ne 0 ) { Write-Warning "The extension $extension was not installed."; }
  }
  $codeSettings = "$env:APPDATA\Code\User\settings.json";
  if( Test-Path -LiteralPath $codeSettings ) {
    Write-Host "   Already set up, left as it is: $codeSettings";
  } else {
    Write-TextFile -Path $codeSettings -Content @'
{
  // Look: Catppuccin Mocha on black
  "workbench.colorTheme": "Catppuccin Mocha",
  "workbench.iconTheme": "catppuccin-mocha",
  "catppuccin.accentColor": "lavender",
  "catppuccin.colorOverrides": { "mocha": { "base": "#000000", "mantle": "#010101", "crust": "#020202" } },
  "window.titleBarStyle": "custom",
  "workbench.startupEditor": "none",

  // Editor
  "editor.fontFamily": "'JetBrainsMono Nerd Font', Consolas, monospace",
  "editor.fontSize": 14,
  "editor.lineHeight": 1.6,
  "editor.fontLigatures": true,
  "editor.semanticHighlighting.enabled": true,
  "editor.minimap.enabled": false,
  "editor.smoothScrolling": true,
  "editor.cursorBlinking": "smooth",
  "editor.cursorSmoothCaretAnimation": "on",
  "editor.guides.bracketPairs": "active",

  // Files: save when you leave the editor, Linux line endings like on your server
  "files.autoSave": "onFocusChange",
  "files.eol": "\n",

  // Console inside VS Code
  "terminal.integrated.defaultProfile.windows": "PowerShell",
  "terminal.integrated.fontSize": 14,
  "terminal.integrated.minimumContrastRatio": 1,

  "git.autofetch": true,
  "telemetry.telemetryLevel": "off"
}
'@;
  }
}

# ---------------------------------------------------------------------------------------------
# Desktop look: GlazeWM (tiling), YASB (bar), Flow Launcher, wallpaper
# ---------------------------------------------------------------------------------------------
if( -not $NoLook ) {
  Write-Step 'Desktop look';
  $config = "$env:USERPROFILE\.config";
  $flow = "$env:APPDATA\FlowLauncher";
  Copy-LookFile 'glazewm\config.yaml' "$env:USERPROFILE\.glzr\glazewm\config.yaml";
  Copy-LookFile 'yasb\config.yaml' "$config\yasb\config.yaml";
  Copy-LookFile 'yasb\styles.css' "$config\yasb\styles.css";
  Copy-LookFile 'fastfetch\config.jsonc' "$config\fastfetch\config.jsonc";
  # These two must exist before the launcher starts for the first time.
  Copy-LookFile 'flowlauncher\Catppuccin Black.xaml' "$flow\Themes\Catppuccin Black.xaml";
  Copy-LookFile 'flowlauncher\Settings.json' "$flow\Settings\Settings.json";
  Install-Tool 'Flow-Launcher.Flow-Launcher';

  # GlazeWM starts at sign-in and starts the bar. Turn it off in Task Manager > Startup apps.
  $glazewm = "$env:ProgramFiles\glzr.io\GlazeWM\glazewm.exe";
  if( Test-Path -LiteralPath $glazewm ) {
    $shell = New-Object -ComObject 'WScript.Shell';
    $link = $shell.CreateShortcut( ( Join-Path -Path ( [Environment]::GetFolderPath( 'Startup' ) ) -ChildPath 'GlazeWM.lnk' ) );
    $link.TargetPath = $glazewm;
    $link.Arguments = 'start';
    $link.Save();
  } else {
    Write-Warning 'GlazeWM is missing. Run the script again.';
  }

  $pictures = Join-Path -Path ( [Environment]::GetFolderPath( 'MyPictures' ) ) -ChildPath 'Wallpapers';
  Copy-LookFile 'wallpaper.png' "$pictures\wallpaper.png";
  Copy-LookFile 'black.png' "$pictures\black.png";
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

  // The main screen always starts at 0,0. Returns how many screens got the picture.
  public static int Apply(string picture, string black, bool both) {
    var desktop = (IDesktopWallpaper) new DesktopWallpaper();
    int done = 0;
    desktop.SetBackgroundColor(0);
    desktop.SetPosition(4);
    for (uint i = 0; i < desktop.GetMonitorDevicePathCount(); i++) {
      string monitor = desktop.GetMonitorDevicePathAt(i);
      Rect r;
      try { r = desktop.GetMonitorRECT(monitor); } catch { continue; }
      bool main = r.Left == 0 && r.Top == 0;
      desktop.SetWallpaper(monitor, both || !main ? picture : black);
      if (both || !main) done++;
    }
    return done;
  }
}
'@;
    $screens = [LookWallpaper]::Apply( "$pictures\wallpaper.png", "$pictures\black.png", ( $WallpaperOn -eq 'both' ) );
    if( $screens -eq 0 ) { Write-Warning 'No second screen found, so the desktop stays black. Connect it and run the script again.'; }
  } catch {
    Write-Warning "The wallpaper was not set: $($_.Exception.Message)";
  }
}

# ---------------------------------------------------------------------------------------------
# Result
# ---------------------------------------------------------------------------------------------
Write-Step 'Result';
Update-SessionPath;
foreach( $tool in 'pwsh', 'git', 'code', 'starship', 'claude', 'codex' ) {
  $found = Get-Command -Name $tool -ErrorAction SilentlyContinue;
  if( $found ) { Write-Host "OK    $tool"; } else { Write-Host "TODO  $tool is missing. Open a new Terminal, or run this script again." -ForegroundColor Yellow; }
}
if( Test-Path -LiteralPath $ReportFile ) {
  foreach( $line in [System.IO.File]::ReadAllLines( $ReportFile ) ) {
    if( $line -like 'TODO*' ) { Write-Host $line -ForegroundColor Yellow; } else { Write-Host $line; }
  }
}
if( Test-Path -LiteralPath "$key.pub" ) {
  Write-Host "`nYour public SSH key (add this line to ~/.ssh/authorized_keys on the laptop):";
  Get-Content -LiteralPath "$key.pub";
}
Write-Host "`nSign out and in again to finish. Then type claude or codex in the console to sign in there.";
if( -not $NoLook ) {
  Write-Host 'Alt+Enter terminal | Alt+Space launcher | Alt+1..9 workspaces | Alt+H/J/K/L move between windows';
  Write-Host 'Alt+Shift+Q close | Alt+Shift+Space floating | Alt+Shift+E quits the tiling desktop and the bar';
}
if( Test-Path -Path "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe" ) {
  Write-Host "`nLast step, by hand: remove Edge. In the window that opens now, search for Edge > ... > Uninstall.";
  Start-Process -FilePath 'ms-settings:appsfeatures';
}
