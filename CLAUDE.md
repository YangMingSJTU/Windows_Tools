# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Repository Overview

This is a Windows Tools collection following a **spec-driven workflow**. Each tool lives in `tools/<tool-name>/` with its own `spec.md` as the source of truth for requirements and acceptance criteria.

Current tools:
- `terminal-beautify`: Web UI for designing and applying Windows terminal themes

## Spec-Driven Development Workflow

**CRITICAL**: Always read `tools/<tool-name>/spec.md` before implementing features. The spec defines:
- Problem statement and user scenarios
- Functional and non-functional requirements
- Technical approach and API contracts
- Acceptance criteria
- Risks and open questions

Workflow:
1. Create/update `spec.md` first
2. Define requirements, non-goals, and acceptance criteria
3. Implement only after spec is clear
4. Validate against acceptance criteria in spec

## Repository Structure

```
tools/<tool-name>/
├── spec.md          # Source of truth for requirements
├── README.md        # Usage instructions
├── src/             # Implementation
├── tests/           # Pester tests
├── assets/          # Static resources
└── scripts/         # Build/test helpers
```

## terminal-beautify Architecture

**Backend** (PowerShell):
- `src/backend/ThemeEngine.psm1`: Core module with theme manipulation logic
- `src/backend/Start-Server.ps1`: HttpListener-based API server (127.0.0.1:47821)
- `src/backend/Apply-Theme.ps1`: Standalone theme application script
- `src/backend/Rollback-Theme.ps1`: Backup restoration script

**Frontend**:
- `src/web/`: Static HTML/CSS/JS served by the API server
- Real-time preview of terminal styles

**Data Flow**:
- Web UI → API endpoints → ThemeEngine.psm1 → Windows Terminal settings.json + Registry (HKCU:\Console)
- Backups stored in `%LOCALAPPDATA%\terminal-beautify\backups\<backupId>`

**API Endpoints** (see spec.md for full contract):
- `GET /api/config/defaults`
- `POST /api/theme/apply?dryRun=true|false`
- `POST /api/theme/rollback`
- `POST /api/script/generate`

## Common Commands

### terminal-beautify

Start web UI:
```powershell
cd tools/terminal-beautify
pwsh -File .\src\terminal-beautify.ps1 -OpenBrowser
```

Apply theme:
```powershell
pwsh -File .\src\backend\Apply-Theme.ps1 -ThemeFile .\assets\templates\theme.template.json
```

Dry run (no changes):
```powershell
pwsh -File .\src\backend\Apply-Theme.ps1 -ThemeFile <path> -DryRun
```

Rollback:
```powershell
pwsh -File .\src\backend\Rollback-Theme.ps1 -BackupId <id>
```

Run tests:
```powershell
cd tools/terminal-beautify
pwsh -File .\scripts\Run-Tests.ps1              # Unit tests only
pwsh -File .\scripts\Run-Tests.ps1 -IncludeIntegration  # With API tests
```

## Testing

- Framework: Pester
- Test files: `tests/*.Tests.ps1`
- Run with `Invoke-Pester` or tool-specific test scripts
- Cover normal flow, parameter validation, and failure paths

## Coding Conventions

- 4-space indentation in PowerShell
- Verb-noun naming for functions (e.g., `Get-SystemInfo`, `Apply-Theme`)
- Tool folders use kebab-case (e.g., `terminal-beautify`)
- Keep scripts idempotent where possible
- Document required permissions for system-modifying scripts
- Use `Set-StrictMode -Version Latest` and `$ErrorActionPreference = "Stop"`

## Important Notes

- **Idempotency**: Reapplying the same theme should not create duplicate entries
- **Safety**: All mutation operations support `-DryRun` and create backups
- **API Security**: Server listens only on loopback (127.0.0.1)
- **JSONC Handling**: Windows Terminal settings.json may have comments/trailing commas
- **Registry Paths**: Console settings in `HKCU:\Console` for legacy CMD/PowerShell

## Git Workflow

- Main branch: `main`
- Use concise imperative commit messages (e.g., "Add disk cleanup script")
- Keep PRs focused on one logical change
- One tool or one feature per PR
