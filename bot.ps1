# OpenProject auto-comment bot
# ----------------------------------------------------------------------------
# Posts step1 comment on every WP without step1 marker.
# Posts step2 comment when WP status equals $Step2Status and step2 marker absent.
# Markers (<!-- bot:step1 -->, <!-- bot:step2 -->) make the bot idempotent.
# ----------------------------------------------------------------------------

# === CONFIG: edit these ======================================================
$Token       = if ($env:OP_TOKEN) { $env:OP_TOKEN } else { "PASTE_YOUR_API_TOKEN_HERE" }
$BaseUrl     = "https://joy.openproject.com"
$ProjectId   = "demo-project"
$TypeName    = $null          # e.g. "Task" or "Bug". $null = all types
$Step2Status = ([char]0xC9C4 + [char]0xD589 + " " + [char]0xC911)  # = "Jin Haeng Jung" (Korean "In progress")
$DryRun      = $false         # $true = print plan only. $false = actually post
# =============================================================================

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$auth     = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("apikey:$Token"))
$headers  = @{ Authorization = "Basic $auth" }
$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path

$step1Marker = "<!-- bot:step1 -->"
$step2Marker = "<!-- bot:step2 -->"

$step1Path = Join-Path $scriptDir "step1.md"
$step2Path = Join-Path $scriptDir "step2.md"
if (-not (Test-Path $step1Path)) { throw "step1.md not found at $step1Path" }
if (-not (Test-Path $step2Path)) { throw "step2.md not found at $step2Path" }

$step1Body = (Get-Content -Raw -Encoding UTF8 $step1Path) + "`n`n$step1Marker"
$step2Body = (Get-Content -Raw -Encoding UTF8 $step2Path) + "`n`n$step2Marker"

function Get-WorkPackages {
  $url = "$BaseUrl/api/v3/projects/$ProjectId/work_packages?pageSize=200"
  $resp = Invoke-RestMethod -Uri $url -Headers $headers
  return $resp._embedded.elements
}

function Get-Activities($wpId) {
  $url = "$BaseUrl/api/v3/work_packages/$wpId/activities"
  $resp = Invoke-RestMethod -Uri $url -Headers $headers
  return $resp._embedded.elements
}

function Test-HasMarker($activities, $marker) {
  foreach ($a in $activities) {
    $raw = $a.comment.raw
    if ($raw -and $raw.Contains($marker)) { return $true }
  }
  return $false
}

function Send-Comment($wpId, $raw) {
  $payload = @{ comment = @{ raw = $raw } } | ConvertTo-Json -Depth 5
  $bytes = [Text.Encoding]::UTF8.GetBytes($payload)
  Invoke-RestMethod -Method Post `
    -Uri "$BaseUrl/api/v3/work_packages/$wpId/activities" `
    -Headers $headers `
    -ContentType "application/json; charset=utf-8" `
    -Body $bytes | Out-Null
}

Write-Host "Project    : $ProjectId"
Write-Host "Step2 status: '$Step2Status'"
Write-Host "Type filter: $(if ($TypeName) { $TypeName } else { '(all)' })"
Write-Host "DryRun     : $DryRun"
Write-Host ""

$wps = Get-WorkPackages
Write-Host "Found $($wps.Count) work packages."
Write-Host ""

$posted = 0
foreach ($wp in $wps) {
  $wpId = $wp.id
  $subject = $wp.subject
  $typeName = $wp._links.type.title
  $statusName = $wp._links.status.title

  if ($TypeName -and $typeName -ne $TypeName) {
    Write-Host ("  [skip type] #{0,-4} type='{1}' subject='{2}'" -f $wpId, $typeName, $subject)
    continue
  }

  $activities = Get-Activities $wpId
  $hasS1 = Test-HasMarker $activities $step1Marker
  $hasS2 = Test-HasMarker $activities $step2Marker

  $needS1 = -not $hasS1
  $needS2 = ($statusName -eq $Step2Status) -and (-not $hasS2)

  if ($needS1) {
    if ($DryRun) {
      Write-Host ("  [DRY  step1] #{0,-4} status='{1}' subject='{2}'" -f $wpId, $statusName, $subject)
    } else {
      Send-Comment $wpId $step1Body
      $posted++
      Write-Host ("  [POST step1] #{0,-4} status='{1}' subject='{2}'" -f $wpId, $statusName, $subject)
    }
  }

  if ($needS2) {
    if ($DryRun) {
      Write-Host ("  [DRY  step2] #{0,-4} status='{1}' subject='{2}'" -f $wpId, $statusName, $subject)
    } else {
      Send-Comment $wpId $step2Body
      $posted++
      Write-Host ("  [POST step2] #{0,-4} status='{1}' subject='{2}'" -f $wpId, $statusName, $subject)
    }
  }

  if (-not $needS1 -and -not $needS2) {
    Write-Host ("  [ok        ] #{0,-4} status='{1}' subject='{2}'" -f $wpId, $statusName, $subject)
  }
}

Write-Host ""
Write-Host "Done. Posted: $posted comments."
