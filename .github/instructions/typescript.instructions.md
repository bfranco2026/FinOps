---
description: 'TypeScript language-level coding standards (strict typing, naming, error handling) applied to every .ts file, framework-agnostic.'
applyTo: '**/*.ts'
---

# TypeScript — Language-Level Instructions

Language rules that apply to **every** `.ts` file — Angular components/services,
tooling scripts, tests, etc. Framework-specific guidance lives in
`angular-tailwind.instructions.md`; these two layer together on Angular files.

## Type Safety
- Enable and honor **strict mode** (`"strict": true`, `strictTemplates`,
  `noImplicitAny`, `strictNullChecks`, `noImplicitReturns`).
- **Avoid `any`.** Use precise types, generics, or **`unknown` + narrowing** when the
  type is genuinely uncertain. Justify any unavoidable `any` with a comment.
- Prefer **type inference** when the type is obvious; add explicit types on public
  APIs, function signatures, and exported members.
- Model data with `interface` / `type`; prefer **discriminated unions** and literal
  types over loose strings/numbers. Use `enum` sparingly (prefer union literals or
  `as const`).
- Enable and respect `readonly` for immutable data; avoid mutating inputs.
- Do not use non-null assertions (`!`) to silence the compiler — handle the null case.

## Code Style & Structure
- **Naming:** `PascalCase` for types/classes/interfaces/enums, `camelCase` for
  variables/functions/members, `UPPER_SNAKE_CASE` for true constants. Do not prefix
  interfaces with `I`.
- One primary export per file where practical; keep files focused and small.
- Prefer `const`; use `let` only when reassignment is required — never `var`.
- Use **strict equality** (`===` / `!==`); avoid truthiness bugs with explicit checks.
- Prefer immutable, pure functions and early returns over deep nesting.
- Use optional chaining (`?.`) and nullish coalescing (`??`) instead of manual guards.
- Keep imports ordered and use path aliases over long relative paths where configured.

## Async & Error Handling
- Use `async/await`; avoid mixing with raw `.then()` chains. Always handle rejected
  promises (no unhandled rejections).
- Type errors as `unknown` in `catch` and narrow before use; never swallow errors
  silently. Throw/propagate typed, meaningful errors.
- Do not leak sensitive data (tokens, PII) into logs or error messages.

## Security & Robustness
- Never use `eval()`, `new Function()`, or `setTimeout`/`setInterval` with dynamic
  code strings.
- Validate and sanitize all external/untrusted input at the boundary.
- No secrets, API keys, or connection strings hardcoded in source.

## Quality
- Lint with ESLint (typescript-eslint) and format with Prettier; treat lint errors as
  build-blocking where practical.
- Write unit tests for non-trivial logic. All code comments and commit messages in
  **English**.
