$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()

enum PathType{
  File      = 0
  Directory = 1
  Other     = 2
}

class EnvironmentVariablePathEntry {
  [string]$Key
  [string]$Value
  [PathType]$PathType

  EnvironmentVariablePathEntry([string]$Key, [string]$Value, [PathType[]]$PathType) {
    $this.Key      = $Key
    $this.Value    = $Value
    $this.PathType = $PathType
  }

  # Sets the environment variable
  [void] Apply() {
    [System.Environment]::SetEnvironmentVariable($this.Key, $this.Value)
    if ($this.PathType -eq [PathType]::Directory -and -not [System.IO.Directory]::Exists($this.Value)) {
      $null = [System.IO.Directory]::CreateDirectory($this.Value)
    }
  }
}

$userProfile = $Env:USERPROFILE
$userName = $Env:USERNAME

# Set my user path ahead of my system path. By default, the system path takes precedence over the user path.
# I want my local binaries to be read on the path before anything on the system.
$env:PATH = @(
  (Get-ItemPropertyValue 'HKCU:\Environment' -Name Path),
  (Get-ItemPropertyValue 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Environment' -Name Path))
    | ForEach-Object { $_.TrimEnd(';') } | Join-String -Separator ';'

$env:USER = $userName

$myEnvironmentVariables = @(
  [EnvironmentVariablePathEntry]::new('AZD_CONFIG_DIR', [System.IO.Path]::Combine($userProfile, '.config', 'azd'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('AZURE_CONFIG_DIR', [System.IO.Path]::Combine($userProfile, '.config', 'azure'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('COPILOT_CACHE_HOME', [System.IO.Path]::Combine($userProfile, '.cache', 'copilot'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('COPILOT_HOME', [System.IO.Path]::Combine($userProfile, '.config', 'copilot'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('DOCKER_CONFIG', [System.IO.Path]::Combine($userProfile, '.config', 'docker'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('DPRINT_CONFIG_DIR', [System.IO.Path]::Combine($userProfile, '.config', 'dprint'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('EDITOR', 'nvim', [PathType]::Other)
  [EnvironmentVariablePathEntry]::new('GLAZEWM_CONFIG_PATH', [System.IO.Path]::Combine($userProfile, '.config', 'glazewm', 'config.yaml'), [PathType]::File)
  [EnvironmentVariablePathEntry]::new('KUBE_EDITOR', 'nvim', [PathType]::Other)
  [EnvironmentVariablePathEntry]::new('KOMOREBI_CONFIG_HOME', [System.IO.Path]::Combine($userProfile, '.config', 'komorebi'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('NVIM_LOG_FILE', [System.IO.Path]::Combine($userProfile, '.cache', 'nvim', 'nvim.log'), [PathType]::File)
  [EnvironmentVariablePathEntry]::new('REX_CONFIG', [System.IO.Path]::Combine($userProfile, '.config', 'rex', 'init.lua'), [PathType]::File)
  [EnvironmentVariablePathEntry]::new('STARSHIP_CACHE', [System.IO.Path]::Combine($userProfile, '.cache', 'starship'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('STARSHIP_CONFIG', [System.IO.Path]::Combine($userProfile, '.config', 'starship', 'starship.toml'), [PathType]::File)
  [EnvironmentVariablePathEntry]::new('STARSHIP_CONFIG_DIR', [System.IO.Path]::Combine($userProfile, '.config', 'starship'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('WHKD_CONFIG_HOME', [System.IO.Path]::Combine($userProfile, '.config', 'whkd'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('XDG_CACHE_HOME', [System.IO.Path]::Combine($userProfile, '.cache'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('XDG_CONFIG_HOME', [System.IO.Path]::Combine($userProfile, '.config'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('XDG_DATA_HOME', [System.IO.Path]::Combine($userProfile, '.local', 'share'), [PathType]::Directory)
  [EnvironmentVariablePathEntry]::new('XDG_STATE_HOME', [System.IO.Path]::Combine($userProfile, '.local', 'state'), [PathType]::Directory)

  # Disable metrics collection.
  [EnvironmentVariablePathEntry]::new('DOTNET_CLI_TELEMETRY_OPTOUT', 'true', [PathType]::File)
  [EnvironmentVariablePathEntry]::new('FUNCTIONS_CORE_TOOLS_TELEMETRY_OPTOUT', 'true', [PathType]::File)
  [EnvironmentVariablePathEntry]::new('TESTINGPLATFORM_TELEMETRY_OPTOUT ', 'true', [PathType]::File)
)

foreach ($envPath in $myEnvironmentVariables) {
  $myEnvironmentVariables.Apply()
}

# Functions
function touch {
  param([string[]]$Files)

  foreach ($file in $Files) {
    # https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_automatic_variables?view=powershell-7.6#executioncontext
    $resolvedPath = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($file)
    if ([System.IO.File]::Exists($resolvedPath)) {
      $now = [System.DateTime]::UtcNow
      [System.IO.File]::SetLastWriteTimeUtc($resolvedPath, $now)
      [System.IO.File]::SetLastAccessTimeUtc($resolvedPath, $now)
    }
    else {
      [System.IO.File]::Create($resolvedPath).Dispose()
    }
  }
}

function Initialize-VsDevPowerShell {
  $vsWhere = "${Env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
  $vsPath = (& $vsWhere -latest -products * -prerelease -property installationPath).Trim()
  Import-Module (Get-ChildItem $vsPath -Recurse -File -Filter Microsoft.VisualStudio.DevShell.dll).FullName
  Enter-VsDevShell -VsInstallPath $vsPath -SkipAutomaticLocation -HostArch "arm64" -Arch "arm64"
}

function Get-ScriptDirectory {
  [CmdletBinding()]
  param()

  $null = Split-Path $MyInvocation.ScriptName
}

function Remove-AllAzureResourceGroups {

  $resourceGroupNames = az group list --query "[?name != 'Default-ActivityLogAlerts'].name" | ConvertFrom-Json
  foreach ($resourceGroupName in $resourceGroupNames) {
    # Check if there are any backup containers within the resource group...
    $vaultNames = az backup vault list --resource-group $resourceGroupName --query "[].name" | ConvertFrom-Json

    # Cleanup the vaults...
    foreach ($vaultName in $vaultNames) {
      $backupIds = az backup item list --resource-group $resourceGroupName --vault-name $vaultName --query "[].{Id:id}"
      $ids = ($backupIds | ConvertFrom-Json).Id -join ' '
      az backup protection disable --ids $ids --yes
      $backupTypes = @( 'AzureIaasVM', 'AzureStorage', 'AzureWorkload', 'MAB' )
      foreach ($backupType in $backupTypes) {
        $backupIds = az backup container list --resource-group $resourceGroupName --vault-name $vaultName --backup-management-type $backupType --query "[].{Id:id}"
        az backup container unregister --ids (($backupIds | ConvertFrom-Json).Id -join ' ') --yes
      }
      az backup vault delete --resource-group $resourceGroupName --name $vaultName --yes
    }
    # Delete the resource group now.
    az group delete --name $resourceGroupName --no-wait --yes -f Microsoft.Compute/virtualMachineScaleSets -f Microsoft.Compute/virtualMachines -f Microsoft.Databricks/workspaces
  }
}

function Update-Scoop {
  scoop update
  scoop update *
  scoop cleanup *
  scoop cache rm *
  return $null
}

function Update-Winget {
  winget upgrade --all --force --purge
  return $null
}

function Get-Base64 {
  [OutputType([string])]
  param([string] $Base64String)

  $bytes = [System.Convert]::FromBase64String($Base64String)
  return [System.Text.Encoding]::UTF8.GetString($bytes)
}

function Set-Base64 {
  [OutputType([string])]
  param([string] $Value)
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($Value)
  return [System.Convert]::ToBase64String($bytes)
}

function Set-Base64FromHex {
  [OutputType([string])]
  param([string] $Value)
  $bytes = for ($i = 0; $i -lt $Value.Length; $i += 2) {
      [Convert]::ToByte($Value.Substring($i, 2), 16)
  }
  return [Convert]::ToBase64String($bytes)
}

function Remove-AllKubeConfigContexts {
  $users = kubectl config get-users;
  foreach ($user in $users) {
    if ($user -ne 'NAME') {
      kubectl config delete-user $user
    }
  }
  $contexts = kubectl config get-contexts
  foreach ($context in $contexts) {
    if (!$context.Contains('NAME')) {
      $contextArray = ($context.Replace( '*', '' ).Trim().Split(' '))
      kubectl config delete-context $contextArray[0]
      kubectl config delete-cluster $contextArray[3]
    }
  }
  Write-Information 'kubectl contexts cleared.'
}

function Update-StarshipInit {
  & starship init powershell --print-full-init
  | Set-Content ([System.IO.Path]::Combine($env:STARSHIP_CACHE, 'init.ps1'))
  Write-Host 'Starship init cache updated. Restart your shell to apply.'
}

function Remove-TempFiles {
  $tempDirs = @(
    [System.IO.Path]::Combine($env:HOMEDRIVE, 'Windows', 'Temp'),
    [System.IO.Path]::Combine($env:LOCALAPPDATA, 'Temp')
  )

  foreach ($dir in $tempDirs) {
    if ([System.IO.Directory]::Exists($dir)) {
      $path=([System.IO.Path]::Combine($dir, '*.*'))
      Write-Host "Deleting all from: ${path}"
      Remove-Item -Recurse -Force $path
    }
  }
}

function Update-AzureCredentials {
  param([string] $TenantId)
  if ([string]::IsNullOrWhiteSpace($TenantId)) {
    throw 'Enter a valid TenantId!'
  }

  az logout
  azd auth logout
  az login --tenant $TenantId
  azd auth login --tenant-id $TenantId
  return $null
}

# If a Dev Drive, or D drive exists.
$devDriveSourcePath = [System.IO.Path]::Combine(
  'D:',
  "$userName",
  'source'
)
$usingDevDrive = ([System.IO.Directory]::Exists($devDriveSourcePath))
if ($usingDevDrive) {
  function cds {
    Set-Location ($devDriveSourcePath)
  }
}

function Remove-PSReadlineCache {
  $appDataPath = $ENV:APPDATA
  $consoleHistoryPath = [System.IO.Path]::Combine($appDataPath, 'Microsoft', 'Windows', 'PowerShell', 'PSReadLine', 'ConsoleHost_history.txt')
  Remove-Item $consoleHistoryPath
}

#PSReadLine
Set-PSReadLineOption -EditMode vi -PredictionSource HistoryAndPlugin -PredictionViewStyle ListView

function open {
  Invoke-Item .
}

function l {
  Get-ChildItem -Force $args
}

function ll {
  Get-ChildItem -Force $args
}

function vi {
  nvim $args
}

function which {
  param($item) Get-Command $item
}

# Developer Setup
if ($usingDevDrive) {
  # Set the NUGET_PACKAGES environment variable
  # This path has a symlink to ~\.nuget\packages
  $env:NUGET_PACKAGES = "D:\$userName\.nuget\packages"
  $env:npm_config_cache = "D:\$userName\packages\npm"
}

# Defer heavy module loads and checks until after the first prompt renders.
$null = Register-EngineEvent -SourceIdentifier PowerShell.OnIdle -MaxTriggerCount 1 -Action {
  Import-Module -Name Terminal-Icons
  Import-Module -Name gsudoModule

  # Check if Code Insiders is installed, and map code => code-insiders.
  $_codeInsiders = [System.IO.Path]::Combine(
    $env:LOCALAPPDATA,
    'Programs',
    'Microsoft VS Code Insiders',
    'bin',
    'code-insiders.cmd'
  )
  if ([System.IO.File]::Exists($_codeInsiders)) {
    Set-Alias -Name code -Value code-insiders -Scope Global
  }
}

# Cache starship init script to avoid spawning a child process on every shell launch.
# The init output is pure function/variable definitions — safe to cache and dot-source.
# Run Update-StarshipInit after updating starship to refresh the cache.
$_starshipInitCache = [System.IO.Path]::Combine(
  $env:STARSHIP_CACHE,
  'init.ps1'
)
if ([System.IO.File]::Exists($_starshipInitCache)) {
  .$_starshipInitCache
}
else {
  & starship init powershell --print-full-init
  | Set-Content ([System.IO.Path]::Combine( $env:STARSHIP_CACHE, 'init.ps1' ))
  Write-Host "Starship cache regenerated. Lines: $((Get-Content ([System.IO.Path]::Combine($env:STARSHIP_CACHE, 'init.ps1'))).Count)"
  .$_starshipInitCache
}

$stopwatch.Stop()
fastfetch
Write-Host "Elapsed: $($stopwatch.Elapsed.TotalSeconds) seconds"
Write-Host "Ticks: $($stopwatch.ElapsedTicks)"

# TODO: Another thing that I have done is build Shim locally, and updated scoop's shim.exe in all directories using the new shim.exe.
# There was an issue where shim.exe was coming back as a x86, and not ARM.
# https://github.com/ScoopInstaller/Shim/issues/9


