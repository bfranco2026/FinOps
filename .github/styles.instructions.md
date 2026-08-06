---
description: 'SCSS/CSS design-system, theming and responsive/premium UI standards for the company Angular frontend.'
applyTo: '**/*.scss, **/*.css'
---

# Styles (SCSS / CSS) — Design System & Premium UI Instructions

Rules for all stylesheets in the Angular frontend. Goal: consistent, accessible,
"premium-grade" UI across every application. These layer with
`angular-tailwind.instructions.md`, `accessibility.instructions.md`, and
`.github/copilot-instructions.md`.

## UI Library & Design System
- Use the **company standard UI library** 
- Use Angular Material as the standard component library.
- Do not restyle library components ad hoc — **theme them centrally** via the
  library's theming API (Material theming) so branding is uniform.
- Define a single **design-token layer** (SCSS variables / CSS custom properties) for
  colors, spacing, typography, radius, shadows, and z-index. Components consume tokens,
  never hardcoded hex values or magic numbers.

## Theming & Dark Mode
- Implement theming with **CSS custom properties** so light/dark and brand themes can
  switch at runtime without rebuilds.
- Provide a **dark mode** and respect `prefers-color-scheme`. Never hardcode
  foreground/background colors outside the token layer.

## Structure & Conventions
- TailwindCSS is the primary styling solution.
- Use SCSS only for:
  Design Tokens
  Complex reusable animations
  Runtime themes
  Cases where Tailwind becomes impractical.
- Follow a consistent class convention (**BEM** recommended: `block__element--modifier`).
- Prefer component-scoped styles (Angular's view encapsulation); avoid global leakage.
  Avoid `::ng-deep` — if unavoidable, scope it tightly and comment why.
- Keep specificity low; **avoid `!important`** except documented utility overrides.
- Use Tailwind utilities.

## Layout & Responsiveness
- Build responsive, **mobile-first** layouts using **CSS Grid** and **Flexbox** (and
  the CDK Layout utilities where useful). Avoid fixed pixel layouts that don't scale.
- Use a consistent spacing scale from the token layer; use `rem` for typography/spacing
  and relative units over hardcoded `px` where possible.
- Define standard breakpoints centrally and reuse them via mixins.

## Motion & Polish
- Keep animations subtle and purposeful; centralize durations/easings as tokens.
- **Respect `prefers-reduced-motion`** and disable/limit non-essential animation.
- Use consistent elevation/shadow and radius tokens for a cohesive "premium" feel.

## Accessibility (see accessibility.instructions.md)
- Maintain **WCAG 2.2 AA** color contrast for text and UI components.
- Never remove focus outlines without providing a clearly visible alternative
  `:focus-visible` style. Ensure interactive targets meet minimum size guidance.

## Performance
- Avoid deeply nested selectors and overly broad universal selectors.
- Bundle fonts/icons **locally** (no external CDN at runtime); subset fonts where
  possible and use `font-display: swap`.
- Keep the critical CSS lean; lazy-load heavy, route-specific styles with their
  feature.

All comments and commit messages in **English**.
