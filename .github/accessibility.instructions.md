---
description: 'WCAG 2.2 AA accessibility standards for the Angular frontend (templates and styles).'
applyTo: '**/*.html, **/*.ts, **/*.scss, **/*.css'
---

# Accessibility (WCAG 2.2 AA) — Frontend Instructions

Accessibility rules for the Angular frontend. Target: **WCAG 2.2 Level AA**. These
layer with `angular.instructions.md` and `styles.instructions.md`. Treat accessibility
as a functional requirement, not an afterthought.

## Semantics & Structure
- Use **native semantic HTML** first (`<button>`, `<a>`, `<nav>`, `<main>`, `<header>`,
  `<ul>`, `<label>`) before reaching for ARIA. **Do not** use `<div>`/`<span>` as
  clickable controls.
- Maintain a logical heading hierarchy (`<h1>`–`<h6>`), one `<h1>` per page/route.
- Provide meaningful landmarks and a "skip to content" link.

## ARIA (only when needed)
- **First rule of ARIA: don't use ARIA if a native element does the job.** Add ARIA
  only to fill gaps; never override correct native semantics.
- Follow WAI-ARIA Authoring Practices for custom widgets (dialogs, menus, tabs,
  comboboxes) — correct roles, states (`aria-expanded`, `aria-selected`), and
  relationships (`aria-controls`, `aria-describedby`).
- Give icon-only buttons an accessible name (`aria-label`); mark decorative images
  `alt=""` / `aria-hidden="true"` and provide real `alt` for informative images.

## Forms
- Every input has an associated `<label>` (or `aria-label`/`aria-labelledby`).
- Associate error messages with fields via `aria-describedby`; set `aria-invalid` on
  invalid fields. Don't rely on color alone to signal errors — include text/icon.
- Announce async validation/results to assistive tech (e.g., `aria-live` regions).

## Keyboard & Focus
- All interactive elements must be **fully keyboard operable** (Tab/Shift+Tab, Enter/
  Space, Escape, arrow keys for composite widgets). No keyboard traps.
- Maintain a visible focus indicator — **never remove focus outlines** without a
  clear `:focus-visible` alternative.
- Manage focus on route changes, dialog open/close, and dynamic content; return focus
  to the triggering element when a dialog closes.

## Visual & Motion
- Meet **WCAG AA contrast**: ≥ 4.5:1 for normal text, ≥ 3:1 for large text and UI
  components/graphical objects.
- Support **200% zoom / text resize** without loss of content or function; use
  relative units and reflow layouts.
- Respect `prefers-reduced-motion`; avoid content that flashes more than 3×/second.
- Ensure minimum target size for interactive controls (WCAG 2.2 target-size guidance).

## Angular-Specific
- Prefer the **Angular CDK a11y** utilities (`FocusTrap`, `LiveAnnouncer`,
  `cdkTrapFocus`, `A11yModule`) for focus management and announcements.
- Use the chosen UI library's accessible components (Angular Material / PrimeNG) rather
  than reinventing accessible widgets.
- Set the document `lang` and update page titles on navigation for screen readers.

## Verification
- Run automated checks (axe / Lighthouse) — code **MUST pass AXE checks** — and
  supplement with manual keyboard + screen-reader testing. Automated tools catch only
  part of the issues.

All comments and commit messages in **English**.
