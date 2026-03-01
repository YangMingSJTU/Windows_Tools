# Repository Guidelines

## Project Structure & Module Organization
This repository is currently minimal:
- `README.md`: project entry point.
- `LICENSE`: licensing terms.
- `tools/`: place for PowerShell utilities and helper scripts.

When adding code, keep related files together under `tools/<area>/` (for example, `tools/network/scan.ps1`). Add tests under a parallel path like `tests/<area>/`.

## Build, Test, and Development Commands
There is no centralized build system yet. Use PowerShell directly for local development:
- `Get-ChildItem -Recurse tools`: list available scripts.
- `pwsh -File tools/<script>.ps1`: run a tool script locally.
- `git status`: verify pending changes before commit.

If you introduce a task runner (for example, `Makefile` or npm scripts), document it in `README.md` and keep command names stable.

## Coding Style & Naming Conventions
- Use 4-space indentation in PowerShell scripts.
- Prefer descriptive, verb-noun script/function names (`Get-SystemInfo`, `Invoke-Backup`).
- Name files in PascalCase or kebab-case consistently within a folder.
- Keep functions small and side effects explicit; validate parameters early.

If formatting/linting is added, prefer `PSScriptAnalyzer` and include its config in the repo.

## Testing Guidelines
No test framework is configured yet. For new functionality:
- Add Pester tests under `tests/` with names like `<Feature>.Tests.ps1`.
- Cover normal flow, parameter validation, and failure paths.
- Run tests with `Invoke-Pester` once Pester tests are present.

## Commit & Pull Request Guidelines
Git history is currently simple (`Initial commit`), so use concise imperative commit subjects:
- Good: `Add disk cleanup script`
- Avoid: `Added stuff` or multi-topic commits

For pull requests:
- Include a short summary of behavior changes.
- Link related issues when applicable.
- Provide before/after command examples for script changes.
- Keep PRs focused on one logical change.

## Security & Configuration Tips
- Do not commit secrets, tokens, or machine-specific credentials.
- Prefer environment variables for sensitive configuration.
- Document required permissions for any script that modifies system state.
