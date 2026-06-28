# install.ps1 — Mira skill installer for Windows (PowerShell)
# Copies skill files to ~/.claude/skills/mira/ and command files to ~/.claude/commands/mira/

$SKILL_DIR = "$env:USERPROFILE\.claude\skills\mira"
$CMD_DIR   = "$env:USERPROFILE\.claude\commands\mira"

Write-Host ""
Write-Host "Installing Mira skill..."
Write-Host "  Skill dir : $SKILL_DIR"
Write-Host "  Command dir: $CMD_DIR"
Write-Host ""

# --- Clean install: remove existing skill dir ---
if (Test-Path $SKILL_DIR) {
    Write-Host "Removing existing skill dir..."
    Remove-Item -Path $SKILL_DIR -Recurse -Force
}

# --- Create destination directories ---
New-Item -ItemType Directory -Path $SKILL_DIR -Force | Out-Null
New-Item -ItemType Directory -Path $CMD_DIR   -Force | Out-Null

# --- Copy skill files (everything except the install scripts) ---
Write-Host "Copying skill files..."
Get-ChildItem -Path $PSScriptRoot | Where-Object {
    $_.Name -notin @("install.ps1", "install.sh")
} | ForEach-Object {
    Copy-Item -Path $_.FullName -Destination $SKILL_DIR -Recurse -Force
}

# --- Copy command files to the global commands directory ---
$CMD_SRC = Join-Path $PSScriptRoot ".claude\commands\mira"
if (Test-Path $CMD_SRC) {
    Write-Host "Copying command files..."
    Copy-Item -Path "$CMD_SRC\*" -Destination $CMD_DIR -Recurse -Force
} else {
    Write-Warning "Command source not found: $CMD_SRC"
}

Write-Host ""
Write-Host "Done. Mira installed successfully."
Write-Host "  Skill files : $SKILL_DIR"
Write-Host "  Commands    : $CMD_DIR"
Write-Host ""
Write-Host "Restart Claude Code (or open a new session) to pick up the /mira:* commands."
