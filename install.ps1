# PenCeh для Windows 10 и новее, в обычном PowerShell:
#   irm https://raw.githubusercontent.com/CodoCeh/penceh/main/install.ps1 | iex

& {
    $ErrorActionPreference = 'Stop'
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

    $base = if ($env:PENCEH_BASE_URL) { $env:PENCEH_BASE_URL } else { 'https://github.com/CodoCeh/penceh/releases/latest/download' }
    $asset = 'penceh-windows-x64.zip'
    $root = Join-Path $env:LOCALAPPDATA 'Programs\PenCeh'
    $exe = Join-Path $root 'penceh.exe'

    if (-not [Environment]::Is64BitOperatingSystem) { Write-Host 'Поддерживается только 64-разрядная Windows.'; return }

    $tmp = Join-Path $env:TEMP ('penceh-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        Write-Host "Скачиваю $asset..."
        Invoke-WebRequest "$base/$asset" -OutFile "$tmp\$asset" -UseBasicParsing
        Invoke-WebRequest "$base/SHA256SUMS.txt" -OutFile "$tmp\SHA256SUMS.txt" -UseBasicParsing
        $line = Get-Content "$tmp\SHA256SUMS.txt" | Where-Object { $_ -match ([regex]::Escape($asset) + '\s*$') } | Select-Object -First 1
        $actual = (Get-FileHash "$tmp\$asset" -Algorithm SHA256).Hash
        if (-not $line -or ($line -split '\s+')[0] -ne $actual) { Write-Host 'Контрольная сумма не совпала, ничего не установлено.'; return }

        Add-Type -AssemblyName System.IO.Compression.FileSystem
        [IO.Compression.ZipFile]::ExtractToDirectory("$tmp\$asset", "$tmp\unpacked")
        New-Item -ItemType Directory -Force -Path $root | Out-Null
        if (Test-Path $exe) {
            try { & $exe stop *> $null } catch { }
            # запущенный exe нельзя перезаписать, но можно переименовать
            Remove-Item "$exe.old*" -Force -ErrorAction SilentlyContinue
            Rename-Item $exe ("penceh.exe.old" + (Get-Random))
        }
        Copy-Item "$tmp\unpacked\penceh.exe" $exe -Force
    } finally {
        Remove-Item $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }

    $userPath = [Environment]::GetEnvironmentVariable('Path', 'User')
    if (($userPath -split ';') -notcontains $root) {
        [Environment]::SetEnvironmentVariable('Path', (($userPath.TrimEnd(';') + ';' + $root).TrimStart(';')), 'User')
    }
    if (($env:Path -split ';') -notcontains $root) { $env:Path = "$env:Path;$root" }

    Write-Host "Установлен $(& $exe --version): $exe"
    Write-Host ''
    if (-not [Console]::IsInputRedirected) {
        & $exe agents
    } else {
        Write-Host 'Подключить к агентам: penceh agents on all'
    }
}
