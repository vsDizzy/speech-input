#Requires -Version 7
<#
.SYNOPSIS
    Downloads GigaAM-v4 RNN-T and converts it to a GGUF for audio.cpp in ./models: streaming, Russian and
    English, with punctuation. Needs a runtime (./download-vulkan.ps1 or ./download-cuda.ps1) and Python 3.
.EXAMPLE
    ./download-model-gigaam.ps1              # q8_0 (~0.27 GB)
.EXAMPLE
    ./download-model-gigaam.ps1 -Model f16   # ~0.48 GB
#>
param(
    [ValidateSet('q8_0', 'f16')]
    [string]$Model = 'q8_0'
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib/Download.psm1') -Force

# Upstream publishes no audio.cpp GGUF of v4, so the official snapshot at this revision is converted with
# the runtime's own converter (tools/gguf/gigaam_asr_convert.py), which needs only numpy and safetensors.
$ModelRepo = 'ai-sage/GigaAM-v4'
$ModelRevision = '180301a192bb45bc2b2ca122e0d4aab24ffe7a96'
$SourceSha256 = [ordered]@{
    'config.json'         = '05bc09964ee47e29c1e926ef01d70978e3d686d102f1ca0324067bead88682ca'
    'e2e_tokenizer.model' = 'f547bcb38e071694ef1ddb25d9d40c86b4ab88cd0b16ab9fd52f27dd52c48e39'
    'raw_tokenizer.model' = 'dcbe2598d1b374065091832970593a06065d498a43fbb1787de73e180d0556bc'
    'model.safetensors'   = '2c38690c38edbd9dfc2190f1a2dacdcfbea2a692078457fc145a6034c031840a'
}
$PythonPackages = @('numpy==2.5.5', 'safetensors==0.8.0')

$output = Join-Path $PSScriptRoot "models/gigaam-v4-rnnt-$Model.gguf"
if (Test-Path $output) {
    Write-Host "ok        $output"
    return
}

$runtime = 'vulkan', 'cuda' | ForEach-Object { Join-Path $PSScriptRoot "runtime/$_" } |
    Where-Object { Test-Path (Join-Path $_ 'audiocpp_gguf.exe') } | Select-Object -First 1
if (-not $runtime) { throw 'No runtime to convert with. Run: ./download-vulkan.ps1' }
$python = (Get-Command python, py -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $python) { throw 'Python 3 is needed to convert the model.' }

$work = Join-Path $PSScriptRoot 'runtime/gigaam-v4-convert'
$source = Join-Path $work 'source'
foreach ($file in $SourceSha256.Keys) {
    Get-VerifiedFile "https://huggingface.co/$ModelRepo/resolve/$ModelRevision/$file" (Join-Path $source $file) $SourceSha256[$file]
}

$venv = Join-Path $work 'venv'
if (-not (Test-Path (Join-Path $venv 'Scripts/python.exe'))) {
    & $python -m venv $venv
    if ($LASTEXITCODE -ne 0) { throw 'Could not create a Python virtual environment.' }
}
$venvPython = Join-Path $venv 'Scripts/python.exe'
& $venvPython -m pip install --quiet --disable-pip-version-check @PythonPackages
if ($LASTEXITCODE -ne 0) { throw 'Could not install the converter''s Python packages.' }

$staging = Join-Path $work 'staging'
& $venvPython -I (Join-Path $runtime 'tools/gguf/gigaam_asr_convert.py') $source "$output.part" `
    --staging-dir $staging --converter (Join-Path $runtime 'audiocpp_gguf.exe') `
    --spec (Join-Path $runtime 'model_specs/gigaam_asr.json') --type $Model --overwrite
if ($LASTEXITCODE -ne 0) { throw 'Conversion failed.' }
Move-Item -Force "$output.part" $output
Remove-Item -Recurse -Force $work
Write-Host "converted $output"
