# push.ps1 - commit the current step and push it to GitHub.
#
# Usage (from the project folder):
#   powershell -ExecutionPolicy Bypass -File .\push.ps1 -Message "Week 2: core analysis"
#
# First run only: installs Git + GitHub CLI if missing, logs you in to GitHub
# (approve once in the browser), creates the public repo and pushes.
# Every later run: add + commit + push.

param(
    [string]$Message = "Update",
    [string]$RepoName = "nyc-rideshare-marketplace-review"
)

# Continue (not Stop): Windows PowerShell 5.1 treats normal git/gh messages on stderr as errors.
# Failures are caught by checking $LASTEXITCODE and throwing.
$ErrorActionPreference = "Continue"
Set-Location $PSScriptRoot

function Refresh-Path {
    $env:Path = [Environment]::GetEnvironmentVariable("Path", "Machine") + ";" +
                [Environment]::GetEnvironmentVariable("Path", "User")
}

function Ensure-Tool($cmd, $wingetId, $label) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Host "Installing $label ..." -ForegroundColor Cyan
        winget install --id $wingetId -e --silent --accept-source-agreements --accept-package-agreements
        Refresh-Path
        if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
            throw "$label was installed but isn't found yet. Close PowerShell, open it again, cd to this folder and re-run the same command."
        }
    }
}

# 1. Tools
Ensure-Tool "git" "Git.Git" "Git"
Ensure-Tool "gh" "GitHub.cli" "GitHub CLI"

# 2. GitHub login (browser, once)
gh auth status *> $null
if ($LASTEXITCODE -ne 0) {
    Write-Host "`nLogging in to GitHub. Press Enter, then approve in the browser window." -ForegroundColor Yellow
    gh auth login --hostname github.com --git-protocol https --web
    if ($LASTEXITCODE -ne 0) { throw "GitHub login did not complete. Re-run the same command to try again." }
}
gh auth setup-git

# 3. Git identity (uses your GitHub name and private noreply email)
if (-not (git config --global user.name)) {
    $name = gh api user --jq '.name // .login'
    git config --global user.name "$name"
}
if (-not (git config --global user.email)) {
    $id = gh api user --jq .id
    $login = gh api user --jq .login
    git config --global user.email "$id+$login@users.noreply.github.com"
}

# 4. Local repo
if (-not (Test-Path ".git")) {
    git init -b main | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "git init failed." }
    Write-Host "Created local Git repo." -ForegroundColor Cyan
}

# 5. Stage, with a safety check that no data files slip in
git add -A
$big = git diff --cached --name-only | Where-Object { $_ -match '\.(parquet|duckdb|duckdb\.wal|part)$' }
if ($big) {
    git reset -q
    throw "Stopped: data files were about to be committed ($($big -join ', ')). Check that .gitignore is in this folder."
}

git diff --cached --quiet
if ($LASTEXITCODE -ne 0) {
    git commit -m $Message | Out-Null
    Write-Host "Committed: $Message" -ForegroundColor Green
} else {
    Write-Host "Nothing new to commit." -ForegroundColor DarkGray
}

# 6. Remote: create the GitHub repo on first run, then push
$hasOrigin = (git remote) -contains "origin"
if (-not $hasOrigin) {
    $login = gh api user --jq .login
    gh repo view "$login/$RepoName" *> $null
    if ($LASTEXITCODE -eq 0) {
        git remote add origin "https://github.com/$login/$RepoName.git"
    } else {
        Write-Host "Creating github.com/$login/$RepoName ..." -ForegroundColor Cyan
        gh repo create $RepoName --public --source . --remote origin `
            --description "Uber/Lyft marketplace health review on 120M NYC TLC trips: SQL (DuckDB), data quality, Power BI"
        if ($LASTEXITCODE -ne 0) { throw "Could not create the GitHub repo." }
    }
}

git push -u origin main
if ($LASTEXITCODE -ne 0) { throw "Push failed. Send a screenshot of this window." }

$url = gh repo view --json url --jq .url
Write-Host "`nDone. Your repo: $url" -ForegroundColor Green
