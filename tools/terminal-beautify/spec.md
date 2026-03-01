# terminal-beautify Tool Spec

## Overview
`terminal-beautify` provides a local web UI to design terminal appearance and immediately preview CMD/PowerShell effects. The tool can generate a PowerShell script and apply the same configuration to the current Windows device with backup and rollback support.

## Goals
- Local web page for font/style selection and real-time preview.
- One-click script generation from selected style.
- Apply styles to Windows Terminal and legacy console (CMD + PowerShell).
- Safe operations with backup, dry-run, and rollback.

## Non-Goals
- Support for third-party terminal emulators in v1.
- Automatic font installation.
- Cloud sync of themes or user profiles.

## User Scenarios
- User tunes fonts/colors/cursor in browser and sees instant terminal preview.
- User exports `Apply-TerminalBeautify.ps1` and runs it to apply current visual style.
- User runs rollback to recover previous terminal configuration.

## Functional Requirements
1. Start local server and host web UI.
2. Expose local API endpoints for defaults, preview, script generation, apply, and rollback.
3. Apply theme to Windows Terminal `settings.json` using non-destructive patching.
4. Apply legacy console appearance using `HKCU:\Console` registry keys.
5. Create backup snapshot before write operations.
6. Support `-DryRun` behavior for no-write validation.
7. Support rollback by backup ID (or latest).

## Non-Functional Requirements
- API listens only on loopback (`127.0.0.1`).
- Re-running apply with same theme remains idempotent.
- Every mutation operation returns machine-readable result summary.

## Technical Approach
- Backend: PowerShell module `src/backend/ThemeEngine.psm1`.
- API host: `src/backend/Start-Server.ps1` (`HttpListener`).
- Frontend: static files under `src/web/`.
- Script wrappers: `Apply-Theme.ps1`, `Rollback-Theme.ps1`.
- Template source: `assets/templates/theme.template.json`.
- Backups: `%LOCALAPPDATA%\terminal-beautify\backups\<backupId>`.

## API Contract
- `GET /api/config/defaults`
- `GET /api/theme/backups`
- `POST /api/preview/render`
- `POST /api/script/generate`
- `POST /api/theme/apply?dryRun=true|false`
- `POST /api/theme/rollback`

## Acceptance Criteria
- Web controls update preview without page reload.
- Generated script executes and applies selected style on Windows device.
- Apply operation creates backup and returns `backupId`.
- Rollback restores prior settings from selected backup.
- Reapply same theme does not create duplicated `TerminalBeautify` scheme entries.

## Risks and Open Questions
- JSONC variations in `settings.json` across terminal versions.
- Registry path differences for PowerShell 7 installations.
- Missing user fonts may require graceful fallback in UI and apply logs.
