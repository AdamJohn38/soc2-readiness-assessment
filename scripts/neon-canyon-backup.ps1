# Neon Canyon Financial - LAB SAMPLE (fictional company)
# Control NC-40 / evidence request PBC-41: backup of the CISO Assistant database, plus a restore test.
#
# What it does:
#   1. Takes a consistent hot backup of the CISO Assistant SQLite database (SQLite online backup API).
#   2. Copies it to a separate backup folder and records its size and SHA-256 hash.
#   3. Restores the copy into a fresh, throwaway container and checks integrity and record counts
#      against the live database.
#   4. Appends one line to the backup log (CSV) and writes a restore test record (TXT) in the evidence folder.
#
# Run it from your ciso-assistant-community folder:
#   cd $HOME\ciso-assistant-community
#   powershell -ExecutionPolicy Bypass -File "$HOME\Desktop\NeonCanyon-Evidence\neon-canyon-backup.ps1"
#
# Privacy: the log uses a fixed lab operator name and relative paths, so your Windows
# username and computer name never appear in the evidence.

param(
    [string]$BackupRoot  = "$HOME\NeonCanyon-Backups",
    [string]$EvidenceDir = "$HOME\Desktop\NeonCanyon-Evidence",
    [string]$Operator    = "nc-admin (lab operator)"
)

$ErrorActionPreference = 'Stop'

function Assert-Ok($what) {
    if ($LASTEXITCODE -ne 0) { throw "$what failed (exit code $LASTEXITCODE)." }
}

$started = Get-Date
$stamp   = $started.ToString('yyyy-MM-dd_HHmmss')
$tmpName = 'backup-in-progress.sqlite3'
$tmpHost = $null

try {
    # --- Locate the live database --------------------------------------------------------
    $db = Get-ChildItem -Path .\db -Filter *.sqlite3 -File -ErrorAction SilentlyContinue |
          Where-Object { $_.Name -ne $tmpName } | Select-Object -First 1
    if (-not $db) { throw "No .sqlite3 database found in .\db. Run this from your ciso-assistant-community folder." }

    # Where the db folder is mounted inside the backend container
    $mounts = docker inspect backend --format '{{range .Mounts}}{{.Destination}}|{{end}}'
    Assert-Ok 'Reading the backend container settings'
    $dbMount = ($mounts -split '\|') | Where-Object { $_ -match '/db$' } | Select-Object -First 1
    if (-not $dbMount) { throw "Could not find the db folder mounted in the backend container." }

    $image = (docker inspect backend --format '{{.Config.Image}}').Trim()
    Assert-Ok 'Reading the backend image name'

    New-Item -ItemType Directory -Force -Path $BackupRoot  | Out-Null
    New-Item -ItemType Directory -Force -Path $EvidenceDir | Out-Null

    # --- 1. Hot backup inside the running container ---------------------------------------
    Write-Host "Backing up $($db.Name) ..."
    $py = "import sqlite3; s=sqlite3.connect('$dbMount/$($db.Name)'); d=sqlite3.connect('$dbMount/$tmpName'); s.backup(d); d.close(); s.close()"
    $tmpHost = Join-Path $db.DirectoryName $tmpName
    docker exec backend uv run python -c $py
    Assert-Ok 'The database backup'

    # --- 2. Move to the backup folder, hash it ---------------------------------------------
    $backupName = "ciso-assistant_$stamp.sqlite3"
    $dest = Join-Path $BackupRoot $backupName
    Move-Item -Path $tmpHost -Destination $dest
    $tmpHost = $null
    $size = (Get-Item $dest).Length
    $hash = (Get-FileHash -Path $dest -Algorithm SHA256).Hash
    $backupFinished = Get-Date

    # --- 3. Restore test -------------------------------------------------------------------
    $check = @'
import sqlite3, sys
c = sqlite3.connect(sys.argv[1])
names = [n for (n,) in c.execute("select name from sqlite_master where type='table'")]
out = ["integrity=" + c.execute("PRAGMA integrity_check").fetchone()[0]]
for t in ["core_appliedcontrol", "core_evidence", "core_complianceassessment", "core_requirementassessment"]:
    out.append(t + "=" + (str(c.execute("select count(*) from " + t).fetchone()[0]) if t in names else "n/a"))
print(";".join(out))
'@
    $checkFile = Join-Path $BackupRoot 'restore_check.py'
    Set-Content -Path $checkFile -Value $check -Encoding ascii

    # Live counts (same check, run against the live database)
    # (Passed in through the db folder the container already shares, instead of docker cp)
    $liveCheck = Join-Path $db.DirectoryName 'restore_check.py'
    Copy-Item -Path $checkFile -Destination $liveCheck -Force
    try {
        $liveRaw = docker exec backend uv run python "$dbMount/restore_check.py" "$dbMount/$($db.Name)"
        Assert-Ok 'Counting live records'
    }
    finally {
        Remove-Item $liveCheck -Force -ErrorAction SilentlyContinue
    }

    # Restore the backup into a fresh, throwaway container (same image, no network) and check it
    Write-Host "Restoring the backup into a throwaway container ..."
    $restoreStarted = Get-Date
    $restoreRaw = docker run --rm --network none --entrypoint sh -v "${BackupRoot}:/b:ro" $image -c ('cp /b/' + $backupName + ' /tmp/restored.sqlite3 && P=$(command -v python3 || command -v python) && $P /b/restore_check.py /tmp/restored.sqlite3')
    Assert-Ok 'The restore test'
    $restoreFinished = Get-Date

    function Parse($raw) {
        $h = @{}
        (($raw | Select-Object -Last 1) -split ';') | ForEach-Object { $k, $v = $_ -split '=', 2; $h[$k] = $v }
        return $h
    }
    $live = Parse $liveRaw
    $rest = Parse $restoreRaw

    $tables  = 'core_appliedcontrol', 'core_evidence', 'core_complianceassessment', 'core_requirementassessment'
    $countsMatch = -not ($tables | Where-Object { $live[$_] -ne $rest[$_] })
    $result  = if ($rest['integrity'] -eq 'ok' -and $countsMatch) { 'PASS' } else { 'FAIL' }

    # --- 4. Evidence: log line + restore record --------------------------------------------
    $row = [pscustomobject]@{
        BackupStarted                 = $started.ToString('yyyy-MM-dd HH:mm:ss')
        BackupFinished                = $backupFinished.ToString('yyyy-MM-dd HH:mm:ss')
        TimeZone                      = 'Pacific (America/Los_Angeles)'
        Operator                      = $Operator
        Source                        = "ciso-assistant-community\db\$($db.Name)"
        BackupFile                    = "NeonCanyon-Backups\$backupName"
        SizeBytes                     = $size
        SHA256                        = $hash
        RestoreIntegrity              = $rest['integrity']
        AppliedControls_LiveVsRestore = "$($live['core_appliedcontrol']) / $($rest['core_appliedcontrol'])"
        Evidence_LiveVsRestore        = "$($live['core_evidence']) / $($rest['core_evidence'])"
        ReqAssessments_LiveVsRestore  = "$($live['core_requirementassessment']) / $($rest['core_requirementassessment'])"
        Result                        = $result
    }
    $logFile = Join-Path $EvidenceDir 'PBC-41_NC-40_backup-log.csv'
    $row | Export-Csv -Path $logFile -Append -NoTypeInformation

    $record = @"
NEON CANYON FINANCIAL - RESTORE TEST RECORD   (LAB SAMPLE - fictional company)
Control: NC-40 Backups and restore testing    Evidence request: PBC-41    SOC 2: A1.2, CC7.5

System:            CISO Assistant (GRC platform) - SQLite database
Operator:          $Operator
Backup started:    $($started.ToString('yyyy-MM-dd HH:mm:ss')) Pacific
Backup finished:   $($backupFinished.ToString('yyyy-MM-dd HH:mm:ss')) Pacific
Backup file:       NeonCanyon-Backups\$backupName
Size:              $size bytes
SHA-256:           $hash

Restore method:    Backup copied into a fresh, isolated container (no network), opened with SQLite
Restore started:   $($restoreStarted.ToString('yyyy-MM-dd HH:mm:ss')) Pacific
Restore finished:  $($restoreFinished.ToString('yyyy-MM-dd HH:mm:ss')) Pacific

Check                               Live      Restored
Integrity check                     -         $($rest['integrity'])
Applied controls                    $($live['core_appliedcontrol'].PadRight(10))$($rest['core_appliedcontrol'])
Evidence records                    $($live['core_evidence'].PadRight(10))$($rest['core_evidence'])
Audits (compliance assessments)     $($live['core_complianceassessment'].PadRight(10))$($rest['core_complianceassessment'])
Requirement assessments             $($live['core_requirementassessment'].PadRight(10))$($rest['core_requirementassessment'])

RESULT:            $result
"@
    $recordFile = Join-Path $EvidenceDir "PBC-41_NC-40_restore-test_$stamp.txt"
    Set-Content -Path $recordFile -Value $record -Encoding utf8

    Write-Host ""
    Write-Host $record
    Write-Host "Log updated:     $logFile"
    Write-Host "Record written:  $recordFile"
}
catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    exit 1
}
finally {
    if ($tmpHost -and (Test-Path $tmpHost)) { Remove-Item $tmpHost -Force }
}
