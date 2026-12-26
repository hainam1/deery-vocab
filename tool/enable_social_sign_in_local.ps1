<#
Turns on Google and Facebook sign-in for the local Supabase stack.

  1. Run once: creates .env.social (ignored by Git) with four empty lines.
  2. Paste the keys into that file. See docs/release/SOCIAL_SIGN_IN.md.
  3. Run again: only the local sign-in container is replaced. Data is untouched.

-Undo puts the previous container back. No remote project is ever contacted, and
no key is printed.
#>
param(
  [string]$Stack = 'capy_reh_a_1223',
  [string]$KeyFile = (Join-Path $PSScriptRoot '..\.env.social'),
  [string[]]$WebAddress = @('http://127.0.0.1:57480', 'http://localhost:57480'),
  [switch]$Undo
)

$ErrorActionPreference = 'Stop'
$name = "supabase_auth_$Stack"
$saved = "${name}_before_social"
$network = "supabase_network_$Stack"

function Invoke-Docker {
  $output = & docker @args
  if ($LASTEXITCODE -ne 0) { throw "docker $($args[0]) failed." }
  $output
}

function Test-Container([string]$container) {
  [bool](& docker ps -a --filter "name=^/$container$" --format '{{.Names}}')
}

function Restore-Saved {
  if (Test-Container $name) { Invoke-Docker rm -f $name | Out-Null }
  Invoke-Docker rename $saved $name | Out-Null
  Invoke-Docker start $name | Out-Null
}

if ($Undo) {
  if (-not (Test-Container $saved)) { throw 'Nothing to undo.' }
  Restore-Saved
  Write-Output 'Previous sign-in settings restored.'
  return
}

if (-not (Test-Path $KeyFile)) {
  [IO.File]::WriteAllLines([IO.Path]::GetFullPath($KeyFile), @(
      'GOOGLE_CLIENT_ID=', 'GOOGLE_CLIENT_SECRET=',
      'FACEBOOK_APP_ID=', 'FACEBOOK_APP_SECRET='))
  Write-Output "Created $([IO.Path]::GetFullPath($KeyFile)). Paste the keys, then run this again."
  return
}

$keys = @{}
foreach ($line in Get-Content $KeyFile) {
  if ($line -match '^\s*([A-Z_]+)\s*=\s*(.*?)\s*$') {
    $keys[$Matches[1]] = $Matches[2].Trim('"', "'")
  }
}
$providers = @(
  @{ Name = 'GOOGLE'; Id = $keys['GOOGLE_CLIENT_ID']; Secret = $keys['GOOGLE_CLIENT_SECRET'] },
  @{ Name = 'FACEBOOK'; Id = $keys['FACEBOOK_APP_ID']; Secret = $keys['FACEBOOK_APP_SECRET'] }
)
foreach ($provider in $providers) {
  if ([bool]$provider.Id -ne [bool]$provider.Secret) {
    throw "$($provider.Name) needs both its ID and its secret."
  }
}
$ready = @($providers | Where-Object { $_.Id })
if (-not $ready) { throw "No keys in $KeyFile yet." }

# Always start from the untouched container, so running twice is safe.
$source = if (Test-Container $saved) { $saved } else { $name }
$current = (Invoke-Docker inspect $source | Out-String | ConvertFrom-Json)[0]
$api = ($current.Config.Env | Where-Object { $_ -like 'API_EXTERNAL_URL=*' }) -replace '^API_EXTERNAL_URL=', ''
$port = ([Uri]$api).Port
# Facebook accepts plain http only for the name "localhost".
$callback = "http://localhost:$port/auth/v1/callback"

$change = [ordered]@{}
$old = ($current.Config.Env | Where-Object { $_ -like 'GOTRUE_URI_ALLOW_LIST=*' }) -replace '^GOTRUE_URI_ALLOW_LIST=', ''
$allowed = @($old -split ',') + $WebAddress + ($WebAddress | ForEach-Object { "$_/**" }) +
  @('capyvocab://login-callback/', 'capyvocab://login-callback/**')
$change['GOTRUE_URI_ALLOW_LIST'] = ($allowed | Where-Object { $_ }) -join ','
foreach ($provider in $ready) {
  $prefix = "GOTRUE_EXTERNAL_$($provider.Name)"
  $change["${prefix}_ENABLED"] = 'true'
  $change["${prefix}_CLIENT_ID"] = $provider.Id
  $change["${prefix}_SECRET"] = $provider.Secret
  $change["${prefix}_REDIRECT_URI"] = $callback
  # Facebook accounts opened with a phone number have no email to share.
  $change["${prefix}_EMAIL_OPTIONAL"] = if ($provider.Name -eq 'FACEBOOK') { 'true' } else { 'false' }
}
$environment = @($current.Config.Env | Where-Object { -not $change.Contains(($_ -split '=', 2)[0]) }) +
  @($change.Keys | ForEach-Object { "$_=$($change[$_])" })

$envFile = [IO.Path]::GetTempFileName()
try {
  [IO.File]::WriteAllLines($envFile, [string[]]$environment)
  if ($source -eq $name) {
    Invoke-Docker stop $name | Out-Null
    Invoke-Docker rename $name $saved | Out-Null
  }
  elseif (Test-Container $name) { Invoke-Docker rm -f $name | Out-Null }
  $labels = @($current.Config.Labels.PSObject.Properties |
      Where-Object { $_.Name -like 'com.*' } |
      ForEach-Object { '--label'; "$($_.Name)=$($_.Value)" })
  Invoke-Docker run -d --name $name --network $network --network-alias auth `
    --restart unless-stopped --env-file $envFile @labels $current.Config.Image @($current.Config.Cmd) | Out-Null

  $settings = $null
  foreach ($try in 1..30) {
    Start-Sleep -Seconds 1
    # Asked from inside the network, so no key is needed.
    $settings = & docker exec $name wget -qO- http://localhost:9999/settings 2>$null
    if ($LASTEXITCODE -eq 0 -and $settings) { break }
  }
  if (-not $settings) { throw 'The sign-in server did not start with these keys.' }
}
catch {
  if (Test-Container $saved) { Restore-Saved }
  throw
}
finally {
  Remove-Item $envFile -Force
}
# The gateway remembers the address of the container that was replaced.
Invoke-Docker restart "supabase_kong_$Stack" | Out-Null

$external = ($settings | ConvertFrom-Json).external
Write-Output "Google: $($external.google)   Facebook: $($external.facebook)"
Write-Output "Address to register with both: $callback"
