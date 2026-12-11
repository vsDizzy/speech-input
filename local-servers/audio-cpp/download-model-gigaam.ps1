#Requires -Version 7
<#
.SYNOPSIS
    Downloads the GigaAM Multilingual-v2 RNN-T model for audio.cpp into ./models: streaming, Russian, English
    and 19 other languages, with punctuation.
.EXAMPLE
    ./download-model-gigaam.ps1              # q8_0 (~0.9 GB)
.EXAMPLE
    ./download-model-gigaam.ps1 -Model f16   # ~1.6 GB
#>
param(
    [ValidateSet('q8_0', 'f16')]
    [string]$Model = 'q8_0'
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'lib/Download.psm1') -Force

# audio-cpp/audio.cpp-gguf at this revision; one GGUF holds both heads, both tokenizers and the
# language-conditioning weights.
$ModelRepo = 'audio-cpp/audio.cpp-gguf'
$ModelRevision = '60fa79690f0d53f363793ed34559f61ce9c8a2c9'
$ModelFolder = 'GigaAM-ASR-GGUF'
$ModelSha256 = @{
    'q8_0' = '8f51325379f1a82eb6b96af1c21e3e9ab1b93177ab95d7dd5e5d6af382ac9d3f'
    'f16'  = '7b1c7272a69f0b6872fcf9b75ef49b599f9c1186ec1b8d1fe02323c22ec1ff10'
}

$file = "gigaam-multilingual-v2-rnnt-$Model.gguf"
Get-VerifiedFile "https://huggingface.co/$ModelRepo/resolve/$ModelRevision/$ModelFolder/$file" (Join-Path $PSScriptRoot "models/$file") $ModelSha256[$Model]
