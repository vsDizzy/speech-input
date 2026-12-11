$Version = '0.9.8'

# Release archives per backend, with the release's asset digests; all are flat and unpack into one folder.
# The CUDA cudart archive carries the CUDA runtime DLLs.
$Runtimes = @{
    'vulkan' = [ordered]@{
        "audio-v$Version-bin-windows-x64-vulkan.zip"      = 'e070fedd88dd7c109d2782aa0e74f8f4b186034cf9528c1aed712f0a833a5624'
    }
    'cuda'   = [ordered]@{
        "audio-v$Version-bin-windows-x64-cuda13.3.zip"    = '2cc9080481dc3387dfec1ab61993b80b7ba322e90e4818969512fb7b7dbd7003'
        "audio-v$Version-cudart-windows-x64-cuda13.3.zip" = 'fafd520e0c8b8183fe7fe7788cda21f4ae0afe011f0f939b2a846f8dd190c09d'
    }
}

function Test-Sha256([string]$Path, [string]$Expected) {
    (Test-Path $Path) -and (Get-FileHash -Algorithm SHA256 $Path).Hash -eq $Expected.ToUpperInvariant()
}

# curl resumes an interrupted .part file; the hash decides whether the result is kept.
function Get-VerifiedFile([string]$Url, [string]$Destination, [string]$Sha256) {
    if (Test-Sha256 $Destination $Sha256) {
        Write-Host "ok        $Destination"
        return
    }
    New-Item -ItemType Directory -Force (Split-Path $Destination) | Out-Null
    $part = "$Destination.part"
    Write-Host "download  $Url"
    & curl.exe --fail --location --continue-at - --output $part $Url
    if ($LASTEXITCODE -ne 0) { throw "Download failed: $Url" }
    if (-not (Test-Sha256 $part $Sha256)) {
        Remove-Item $part
        throw "SHA-256 mismatch for $Url"
    }
    Move-Item -Force $part $Destination
}

function Install-Runtime([string]$Backend) {
    if (-not $IsWindows) { throw 'The prebuilt runtime here is Windows-only.' }

    $root = Split-Path $PSScriptRoot
    $archives = $Runtimes[$Backend]
    $name = @($archives.Keys) -join ' '
    $target = Join-Path $root "runtime/$Backend"
    $marker = Join-Path $target '.version'
    if ((Test-Path $marker) -and (Get-Content $marker) -eq $name) {
        Write-Host "ok        $target"
        return
    }

    foreach ($zip in $archives.Keys) {
        Get-VerifiedFile "https://github.com/0xShug0/audio.cpp/releases/download/v$Version/$zip" (Join-Path $root "runtime/$zip") $archives[$zip]
    }
    if (Test-Path $target) { Remove-Item -Recurse -Force $target }
    foreach ($zip in $archives.Keys) {
        Expand-Archive (Join-Path $root "runtime/$zip") $target -Force
        Remove-Item (Join-Path $root "runtime/$zip")
    }
    Set-Content $marker $name
    Write-Host "installed $target"
}

Export-ModuleMember -Function Get-VerifiedFile, Install-Runtime -Variable Version
