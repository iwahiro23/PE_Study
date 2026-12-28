param(
    [switch]$NoGit
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location $repo

$script:errors = 0
$script:warnings = 0

function Write-Check([string]$message) { Write-Host "[OK] $message" -ForegroundColor Green }
function Write-Warn([string]$message) { $script:warnings++; Write-Host "[WARN] $message" -ForegroundColor Yellow }
function Write-ErrorCheck([string]$message) { $script:errors++; Write-Host "[ERROR] $message" -ForegroundColor Red }

Write-Host "PE_Study health check: $repo"

$required = @(
    'AGENTS.md', 'README.md'
)
foreach ($path in $required) {
    if (Test-Path -LiteralPath $path) { Write-Check $path }
    else { Write-ErrorCheck "missing: $path" }
}

# 現在の入口資料だけを点検し、過去試験資料に残る古い相対リンクは対象外にする。
$markdown = Get-ChildItem -File -Filter '*.md'
$linkPattern = '\[[^\]]*\]\(([^)]+)\)'
$broken = @()

foreach ($file in $markdown) {
    $content = Get-Content -LiteralPath $file.FullName -Raw -Encoding UTF8
    foreach ($match in [regex]::Matches($content, $linkPattern)) {
        $target = $match.Groups[1].Value.Trim()
        if ([string]::IsNullOrWhiteSpace($target) -or $target -match '^(https?|mailto):') { continue }
        $target = $target.Split('#')[0]
        if ([string]::IsNullOrWhiteSpace($target)) { continue }
        try { $decoded = [Uri]::UnescapeDataString($target) } catch { $decoded = $target }
        $decoded = $decoded -replace '/', [IO.Path]::DirectorySeparatorChar
        $resolved = Join-Path $file.DirectoryName $decoded
        if (-not (Test-Path -LiteralPath $resolved)) {
            $broken += "{0}: {1}" -f $file.FullName.Substring($repo.Length + 1), $target
        }
    }
}
if ($broken.Count -eq 0) { Write-Check 'local Markdown links' }
else {
    foreach ($item in $broken) { Write-Warn "broken local link: $item" }
}

if (-not $NoGit -and (Test-Path -LiteralPath ".git")) {
    $git = @(git status --short)
    if ($git.Count -eq 0) { Write-Check "Git working tree clean" }
    else { Write-Warn "Git working tree has $($git.Count) change(s); review before committing" }
}

Write-Host "Summary: errors=$script:errors warnings=$script:warnings"
if ($script:errors -gt 0) { exit 1 }
