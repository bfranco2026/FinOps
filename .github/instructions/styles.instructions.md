---
description: 'CSS/SCSS styling, theming, design tokens, and responsive UI standards for the company frontend.'
applyTo: '**/*.scss, **/*.css'
---

# Styling & Design Tokens — CSS/SCSS Instructions

Rules for all stylesheets in the frontend. Goal: consistent, accessible,
"premium-grade" UI across every application. These layer with
`angular-tailwind.instructions.md`, `accessibility.instructions.md`, and
`.github/copilot-instructions.md`.

## Design System & Theming
- Define a single **design-token layer** (CSS custom properties) for
  colors, spacing, typography, radius, shadows, and z-index. Components consume tokens,
  never hardcoded hex values or magic numbers.
- Token structure must be framework-agnostic and reusable across projects.

## Theming & Dark Mode
- Implement theming with **CSS custom properties** so light/dark and brand themes can
  switch at runtime without rebuilds.
- Provide a **dark mode** and respect `prefers-color-scheme`. Never hardcode
  foreground/background colors outside the token layer.
- Define tokens for both light and dark variants in a centralized tokens file (CSS or preprocessor).

## Structure & Conventions
- Use **CSS custom properties** as the primary styling foundation.
- Use SCSS/SASS only for:
  - Complex reusable animations
  - Mixin logic for consistent patterns
  - Cases where CSS custom properties alone become impractical
- Follow a consistent class convention (**BEM** recommended: `block__element--modifier`).
- Prefer component-scoped styles; avoid global style leakage.
  Avoid deep nesting and `::ng-deep` — if unavoidable, scope tightly and comment why.
- Keep specificity low; **avoid `!important`** except for documented utility overrides.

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
- Use semantic CSS that supports screen readers and keyboard navigation.

## Performance
- Avoid deeply nested selectors and overly broad universal selectors.
- Bundle fonts/icons **locally** (no external CDN at runtime); subset fonts where
  possible and use `font-display: swap`.
- Keep the critical CSS lean; lazy-load heavy, route-specific styles with their
  feature.

All comments and commit messages in **English**.
