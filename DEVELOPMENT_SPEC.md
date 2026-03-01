# Windows Tools Development Spec

## 1. Scope
This repository follows a spec-driven workflow to build a collection of Windows tools.
Each tool is isolated in its own folder under `tools/` and must include a dedicated `spec.md`.

## 2. Repository Layout
- `tools/<tool-name>/spec.md`: source of truth for the tool's requirements and acceptance criteria.
- `tools/<tool-name>/src/`: implementation scripts or source code.
- `tools/<tool-name>/tests/`: automated tests.
- `tools/<tool-name>/assets/`: static assets (icons, sample configs, screenshots).
- `tools/<tool-name>/scripts/`: helper scripts for build/test/release tasks.

## 3. Spec-First Workflow
1. Create `tools/<tool-name>/spec.md`.
2. Define problem statement, user scenarios, functional requirements, non-goals, and acceptance criteria.
3. Break implementation into milestones/tasks in the same spec.
4. Implement only after requirements are reviewed.
5. Validate with tests and acceptance checklist.

## 4. Required `spec.md` Structure
Every tool spec should include these sections:
- Overview
- Goals
- Non-Goals
- User Scenarios
- Functional Requirements
- Non-Functional Requirements
- Technical Approach
- Milestones
- Acceptance Criteria
- Risks and Open Questions

## 5. Naming and Quality Rules
- Tool folder names use kebab-case, e.g. `terminal-beautify`.
- Keep scripts idempotent where possible and document required permissions.
- Add tests for each critical feature before release.
- Keep changes focused: one tool or one logical change per PR.

## 6. Definition of Done
A tool is considered done when:
- `spec.md` requirements are fully implemented.
- Acceptance criteria are testable and passed.
- Basic usage instructions exist in the tool folder (`README.md`).
