#Requires -RunAsAdministrator

# ==== НАСТРОЙКИ ====
$Extensions = @('.doc', '.docx', '.xls', '.xlsx', '.odt', '.ods', '.rtf', '.tex')
$DestFolder       = 'Documents_Backup'
$CreateEmptyDirs  = $false   # $true — создавать на флешке и пустые папки
$SkipFolders      = @(
    'Windows', 'Program Files', 'Program Files (x86)', 'ProgramData',
    '$Recycle.Bin', 'System Volume Information', 'Recovery',
    'AppData', 'node_modules', '.git', 'Temp'
)
$LogFile = Join-Path $env:USERPROFILE "copy_docs_log_$(Get-Date -Format 'yyyyMMdd_HHmmss').txt"

# ==== ВЫБОР ФЛЕШКИ ====
$drives = Get-CimInstance Win32_LogicalDisk | Where-Object { $_.DriveType -eq 2 }
if (-not $drives) {
    Write-Host "Флешка не найдена. Подключите USB-накопитель." -ForegroundColor Red
    exit 1
}

Write-Host "Найденные съёмные диски:" -ForegroundColor Cyan
$drives | ForEach-Object {
    $sizeGB = [math]::Round($_.Size / 1GB, 1)
    $freeGB = [math]::Round($_.FreeSpace / 1GB, 1)
    Write-Host ("  {0}  {1}  (свободно {2} ГБ из {3} ГБ)" -f `
        $_.DeviceID, $_.VolumeName, $freeGB, $sizeGB)
}

if ($drives.Count -eq 1) {
    $usb = $drives[0]
    Write-Host "Использую: $($usb.DeviceID)" -ForegroundColor Yellow
} else {
    $choice = Read-Host "Введите букву диска (например, E)"
    $usb = $drives | Where-Object { $_.DeviceID -eq "$($choice.ToUpper()):" }
    if (-not $usb) { Write-Host "Диск не найден." -ForegroundColor Red; exit 1 }
}

$usbLetter = $usb.DeviceID.Replace(':','')
$DestPath  = Join-Path "$($usb.DeviceID)\" $DestFolder
if (-not (Test-Path $DestPath)) {
    New-Item -ItemType Directory -Path $DestPath -Force | Out-Null
}
Write-Host "Назначение: $DestPath" -ForegroundColor Green

# ==== ВСПОМОГАТЕЛЬНЫЕ ФУНКЦИИ ====
function Test-SkipPath {
    param([string]$Path)
    foreach ($skip in $SkipFolders) {
        if ($Path -match [regex]::Escape("\$skip\")) { return $true }
    }
    return $false
}

# Строит относительный путь: C:\Users\Ivan\a.docx -> C\Users\Ivan\a.docx
function Get-RelativeTarget {
    param([string]$FullName, [string]$DestRoot)
    $drive = $FullName.Substring(0,1)                    # 'C'
    $rest  = $FullName.Substring(3)                      # 'Users\Ivan\a.docx'
    return (Join-Path (Join-Path $DestRoot $drive) $rest)
}

# ==== СБОР СПИСКА ФАЙЛОВ ====
$drivesToScan = Get-PSDrive -PSProvider FileSystem |
                Where-Object { $_.Used -ne $null -and $_.Name -ne $usbLetter }

$files = New-Object System.Collections.Generic.List[object]
$allDirs = New-Object System.Collections.Generic.List[string]

$i = 0
foreach ($d in $drivesToScan) {
    $root = "$($d.Name):\"
    $i++
    Write-Progress -Id 1 -Activity "Сканирование дисков" `
        -Status "Диск $root" `
        -PercentComplete ([int](100 * $i / $drivesToScan.Count))

    Get-ChildItem -Path $root -Recurse -File -Force -ErrorAction SilentlyContinue |
        Where-Object {
            $Extensions -contains $_.Extension.ToLower() -and
            -not (Test-SkipPath $_.FullName) -and
            $_.FullName -notlike "*\$DestFolder\*"
        } |
        ForEach-Object { $files.Add($_) }

    if ($CreateEmptyDirs) {
        Get-ChildItem -Path $root -Recurse -Directory -Force -ErrorAction SilentlyContinue |
            Where-Object { -not (Test-SkipPath $_.FullName) } |
            ForEach-Object { $allDirs.Add($_.FullName) }
    }
}
Write-Progress -Id 1 -Activity "Сканирование дисков" -Completed

$totalFiles = $files.Count
$totalBytes = ($files | Measure-Object -Property Length -Sum).Sum
if (-not $totalBytes) { $totalBytes = 0 }

Write-Host ("`nНайдено файлов: {0} (общий размер ≈ {1} МБ)" -f `
    $totalFiles, [math]::Round($totalBytes/1MB,1)) -ForegroundColor Cyan

# ==== ПРОВЕРКА МЕСТА ====
if ($usb.FreeSpace -lt $totalBytes) {
    Write-Host ("ВНИМАНИЕ: свободно {0} МБ, а нужно {1} МБ!" -f `
        [math]::Round($usb.FreeSpace/1MB,1), [math]::Round($totalBytes/1MB,1)) `
        -ForegroundColor Red
    $ans = Read-Host "Продолжить? (y/n)"
    if ($ans -ne 'y') { exit 1 }
}

# ==== КОПИРОВАНИЕ ====
$copied = 0; $errors = 0; $doneBytes = 0
$copiedList = New-Object System.Collections.Generic.List[object]
$copyStart = Get-Date

for ($k = 0; $k -lt $files.Count; $k++) {
    $src = $files[$k]
    $dst = Get-RelativeTarget -FullName $src.FullName -DestRoot $DestPath
    $dstDir = Split-Path $dst -Parent

    $status = "Копирование: $($src.Name)"
    $pct = [int](100 * $k / $totalFiles)
    Write-Progress -Id 1 -Activity "Копирование документов" `
        -Status $status -PercentComplete $pct `
        -CurrentOperation ("{0} / {1}" -f $k, $totalFiles)

    try {
        if (-not (Test-Path $dstDir)) {
            New-Item -ItemType Directory -Path $dstDir -Force | Out-Null
        }
        # Разрешение коллизий: если файл уже есть — суффикс _1, _2
        $target = $dst
        $n = 1
        while (Test-Path $target) {
            $base = [System.IO.Path]::GetFileNameWithoutExtension($dst)
            $ext  = [System.IO.Path]::GetExtension($dst)
            $target = Join-Path $dstDir ("{0}_{1}{2}" -f $base, $n, $ext)
            $n++
        }
        Copy-Item -LiteralPath $src.FullName -Destination $target -ErrorAction Stop
        $copied++
        $doneBytes += $src.Length
		$copiedList.Add([PSCustomObject]@{
            Name   = $src.Name
            Source = $src.FullName
            Target = $target
        })
        Add-Content -Path $LogFile -Value "OK   $($src.FullName) -> $target" -Encoding UTF8
    } catch {
        $errors++
        Add-Content -Path $LogFile -Value "ERR  $($src.FullName) :: $($_.Exception.Message)" -Encoding UTF8
    }
}
Write-Progress -Id 1 -Activity "Копирование документов" -Completed

# ==== ПУСТЫЕ ПАПКИ (опционально) ====
if ($CreateEmptyDirs -and $allDirs.Count -gt 0) {
    Write-Host "`nСоздаю пустые папки..." -ForegroundColor Cyan
    $j = 0
    foreach ($dir in $allDirs) {
        $j++
        Write-Progress -Id 2 -Activity "Создание пустых папок" `
            -Status $dir -PercentComplete ([int](100 * $j / $allDirs.Count))
        $rel  = $dir.Substring(3)
        $drive = $dir.Substring(0,1)
        $tgt  = Join-Path (Join-Path $DestPath $drive) $rel
        try {
            if (-not (Test-Path $tgt)) {
                New-Item -ItemType Directory -Path $tgt -Force | Out-Null
            }
        } catch { }
    }
    Write-Progress -Id 2 -Activity "Создание пустых папок" -Completed
}

# ==== ИТОГИ ====
$elapsed = (Get-Date) - $copyStart
$speed = if ($elapsed.TotalSeconds -gt 0) {
    [math]::Round($doneBytes / 1MB / $elapsed.TotalSeconds, 2)
} else { 0 }

$summary = @"

========================================
Найдено файлов : $totalFiles
Скопировано    : $copied
Ошибок         : $errors
Объём          : $([math]::Round($doneBytes/1MB,1)) МБ
Время          : $([math]::Round($elapsed.TotalSeconds,1)) сек  (~$speed МБ/с)
Лог            : $LogFile
========================================
"@
Write-Host $summary -ForegroundColor Yellow
Add-Content -Path $LogFile -Value $summary -Encoding UTF8

# ==== СПИСОК СКОПИРОВАННЫХ ФАЙЛОВ В КОРЕНЬ ФЛЕШКИ ====
if ($copiedList.Count -gt 0) {
    $listFile = Join-Path "$($usb.DeviceID)\" ("copied_files_{0}.txt" -f (Get-Date -Format 'yyyyMMdd_HHmmss'))

    $header = @"
Список скопированных файлов
Дата: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Всего файлов: $($copiedList.Count)
Назначение: $DestPath
============================================================

"@

    $lines = $copiedList |
        Sort-Object -Property Name |
        ForEach-Object {
            "{0}`r`n    Источник: {1}`r`n    Куда:     {2}`r`n" -f $_.Name, $_.Source, $_.Target
        }

    $content = $header + ($lines -join "`r`n")
    Set-Content -Path $listFile -Value $content -Encoding UTF8 -NoNewline

    Write-Host "Список скопированных файлов сохранён: $listFile" -ForegroundColor Green
} else {
    Write-Host "Список не создан: не было успешно скопированных файлов." -ForegroundColor Yellow
}