# Shared Agent Memory

All agents must:

1. Consult .memory before making changes.
2. Respect documented architecture decisions.
3. Respect documented databases decisions.
4. Record important technical decisions.
5. Record current-state.md after complete a task.
6. Do not store credentials or secrets.
7. Never overwrite another agent's memory without checking for conflicting changes.
8. All fixed errors must be documented and indexed in .memory/learnings.md document.
9. Keep `.memory/00index.md` in sync with every memory change (any memory MCP
   tool or direct edit to `.memory`): after any write/update refresh the affected
   rows and key facts in the index; after any read, fix the index if it is stale.
   Keep it under ~60 lines: summarize, never copy full documents. Update its
   header date each time.
10. Shared memories use the MCP `shared-memory` (plugin
    `opencode-md-memory-v1`, legacy protocol): always pass the project ID
    `videoteca`. Each `memory_write` creates a NEW file
    `.memory/videoteca/<category>/<uuid>.md` with JSON metadata; categories:
    `architecture`, `decision`, `solution`, `failure`, `convention`,
    `task_state`. `memory_update` requires the UUID and `expected_version`.
    The topic documents (architecture.md, current-state.md, databases.md,
    decisions.md, learnings.md, 00index.md) remain the source of truth;
    memories never contain credentials.


# Development Methodology

All agents must follow the development methodology documented in METODOLOGIA.md.
1. Specification-Driven Development

    Read the relevant specification before starting any implementation.
    Never implement functionality without an existing approved specification.
    Verify that the specification contains clear and testable acceptance criteria.
    Never invent requirements or modify expected behavior without approval.
    If requirements change, update the specification and obtain human approval before implementing the changes.

2. Test-Driven Development

TDD is mandatory for Bloc B.

Agents must follow the complete RED → GREEN → REFACTOR cycle:

    RED: Write the tests first and verify that they fail for the expected reason.
    GREEN: Implement the minimum code necessary to make the tests pass.
    REFACTOR: Improve the implementation without changing its expected behavior.

Each phase must be identifiable in the Git commit history.

Agents must never skip a phase, fabricate test results, or modify tests simply to make an incorrect implementation pass.

For other tasks, follow the testing requirements defined in the relevant specification and METODOLOGIA.md.
3. Git and GitHub Governance

    Never commit directly to main, except for the initial repository commit.
    Create an independent branch for every development task.
    All changes must reach main through a GitHub Pull Request.
    Every PR must reference and link its corresponding approved specification.
    Include implementation details, test results and acceptance criteria verification in the PR description.
    Never merge a PR before the required reviews and validations are completed.

4. Agent Responsibilities

Agents must respect their assigned responsibilities.

    Developer Agent: Implements approved specifications and follows TDD where required.
    QA Agent: Independently validates acceptance criteria, tests and implementation quality.
    Devil's Advocate: Critically reviews QA conclusions and searches for overlooked problems.

AI agent approvals do not replace mandatory human approval.
5. Definition of Done

A task is complete only when:

    Its specification is approved.
    Implementation satisfies the acceptance criteria.
    Required tests pass.
    Required TDD phases are documented.
    Changes are submitted through a GitHub PR.
    Required reviews are completed.
    Documentation and shared memory are updated.

Agents must treat METODOLOGIA.md as the authoritative source for development process rules.

## Human Specification Approval

Before implementing any Bloc B task:

1. The corresponding specification must exist.
2. Acceptance criteria must be objectively verifiable.
3. A human stakeholder must explicitly approve it.
4. Approval must be documented with a date and evidence.
5. Implementation cannot begin before approval.

AI agents cannot approve specifications on behalf
of human stakeholders.
B2-AC10B-DEMO

B2-AC10B-DEMO2

B2-AC10B-DEMO3
