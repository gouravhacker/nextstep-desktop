[CmdletBinding()]
param(
    [string]$PartsDirectory = ".",
    [string]$OutputPath = ".\NextStep-Desktop-2026.06.15-r8-UEFI-x86_64.iso"
)

$ErrorActionPreference = "Stop"
$expectedHash = "AE357550B3F6C7B637C687AE34D4E75D51B4AE8B86F6C11DE2CAE1C18CC61DF5"
$pattern = "NextStep-Desktop-2026.06.15-r8-UEFI-x86_64.iso.part*"
$parts = @(Get-ChildItem -LiteralPath $PartsDirectory -Filter $pattern |
    Sort-Object Name)

if ($parts.Count -ne 3) {
    throw "Expected 3 numbered ISO parts in '$PartsDirectory'; found $($parts.Count)."
}

$resolvedOutput = [System.IO.Path]::GetFullPath($OutputPath)
$output = [System.IO.File]::Create($resolvedOutput)
try {
    foreach ($part in $parts) {
        Write-Host "Adding $($part.Name)"
        $input = [System.IO.File]::OpenRead($part.FullName)
        try {
            $input.CopyTo($output, 8MB)
        }
        finally {
            $input.Dispose()
        }
    }
}
finally {
    $output.Dispose()
}

$actualHash = (Get-FileHash -LiteralPath $resolvedOutput -Algorithm SHA256).Hash
if ($actualHash -ne $expectedHash) {
    Remove-Item -LiteralPath $resolvedOutput -Force
    throw "ISO verification failed. The reconstructed file was removed."
}

Write-Host "ISO verification passed: $resolvedOutput"
