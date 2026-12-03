# Project agent instructions

<!--
  Portable project instructions, installed by ai-stuff into a repository root.
  Replace the <placeholders> and delete sections that do not apply.
  Read by Codex, Antigravity, and opencode; CLAUDE.md imports it for Claude Code.
  Keep the "Subagent usage" section — it applies even when the
  dispatching-parallel-agents skill is not loaded.
-->

## Project

<What this project is, who it is for, and its current status (prototype / beta /
production). Note anything an agent must know before touching code.>

## Stack and layout

- <Languages, frameworks, package manager>
- <Where the important code lives; entry points>
- <Generated files and anything that must not be edited by hand>

## Commands

- Install: `<cmd>`
- Dev: `<cmd>`
- Test: `<cmd>`
- Lint / typecheck: `<cmd>`
- Build: `<cmd>`

Run the relevant checks before declaring work done.

## JavaScript dependencies

- Use pnpm for every JS/TS project: `pnpm install`, `pnpm add`, `pnpm exec`. Never
  `npm install`/`npm ci` or yarn; `npm run` and `npx` are fine on a pnpm install.
  The maintainer's machines share one global pnpm store (`virtualStoreType: global`),
  so each project's `node_modules` is only links; an npm install duplicates every
  package again.
- Commit `pnpm-lock.yaml`; never add a `package-lock.json`. Convert an existing one
  with `pnpm import`, then delete it and the npm-built `node_modules`.
- pnpm refuses unapproved dependency build scripts (`ERR_PNPM_IGNORED_BUILDS`).
  Approve the ones that are needed in `pnpm-workspace.yaml`, e.g.
  `allowBuilds: { esbuild: true }`.
- A library that uses a package it does not declare (it worked under npm only
  because npm hoisted it) shows up as missing modules or implicit `any` from its
  types. Fix it in `pnpm-workspace.yaml`: `addMissingPeerTypes: true` for `@types`
  of peers such as React, `packageExtensions` for an undeclared dependency.

## Coding style and rules

- Follow existing patterns and match the surrounding code.
- Do not over-rely on OOP when a simpler structure fits.
- Do not add helper functions when an equivalent already exists in a library
  that is already in use.
- Prefer the standard library and existing dependencies over new ones.
- Do not add comments unless asked.
- Network services listen on `127.0.0.1` by default and are published
  through a reverse proxy. Binding to `0.0.0.0`, `*` or `[::]` exposes the port
  on every address of the host, including a public IPv6 address that no NAT
  hides; do that only for a service with its own authentication, on a host that
  blocks or limits inbound IPv6. Note the bind address in the deploy docs.
- <Project-specific conventions>

## Testing and verification

- Write tests before implementation where practical.
- When a test fails, fix the code — not the test — unless the test asserts the
  wrong behavior. Never weaken a test just to make it pass.
- Static types, linters, and checkers are part of "done".

## Output-heavy commands

- **Delegate output-heavy commands to a cheap model.** When a command's output
  is large but the answer you need is small (parsing logs, sifting build or CI
  output, scanning long dumps), prefer handing it to a cheap subagent and
  taking back only the conclusion: DeepSeek via the `deepseek` MCP
  (`run_task`) or Claude Haiku. Give it the exact command and what to report;
  it reads, it does not edit. This is the one exception to the opt-in rule in
  "Subagent usage".
- **Test runs print failures, not passes.** Run suites in a mode that hides
  passing tests and shows only failures plus the summary: e.g. `cargo test -q`,
  `cargo nextest run --status-level fail`, `pytest -q`, `vitest --reporter=dot`,
  `go test ./...` without `-v`, `dotnet test -v q`. If the runner has no such
  mode, filter its output down to the failures. Never pull hundreds of passing
  lines into context.

## Planning

- For large tasks, plan first with a strong model, then implement with cheaper
  models to save tokens.
- State the goal and the stopping condition before starting.

## Subagent usage

These rules are always in effect, even when the `dispatching-parallel-agents`
skill is not loaded. If you do dispatch subagents, follow them; the skill has
the full workflow.

- **Explicit opt-in only.** Never dispatch, spawn, or delegate to subagents
  unless the developer explicitly asks for it in the current task (e.g. "use
  subagents", "dispatch these in parallel", "delegate this"). A task looking
  parallelizable is not authorization, and neither is a past instruction. If
  parallel work would clearly help, ask once; absent a yes, do the work yourself,
  sequentially. Exception: delegating an output-heavy command to a cheap model
  (see "Output-heavy commands") needs no opt-in.
- **Cheap models for subagents.** The coordinating session runs the expensive
  model; helpers run a cheap/fast one: ChatGPT Luna, DeepSeek v4.1 Flash, Claude
  Sonnet, or Muse-Spark. Pick the cheapest that can do the job, never silently a
  premium model, and state the chosen model in the dispatch and the summary.
- **Poll at the harness cadence.** Polling too often destroys prompt-cache
  retention. Claude Code: check every 4 minutes. Codex and opencode running
  OpenAI models: check every 25 minutes, otherwise wait for completion, and do
  not poll faster. Manual polling only — no tight auto-poll loops. If a result
  arrives earlier, use it immediately.
