---
description: Angular + TailwindCSS development standards and best practices
applyTo: "**/*.ts,**/*.html,**/*.css,**/*.scss,angular.json"
---

# Angular + Tailwind Development Standards

## Core Principles

When generating Angular code:

- Prefer Angular latest stable patterns.
- Prefer Standalone Components instead of NgModules when possible.
- Prefer Signals for local state management.
- Use RxJS only when asynchronous streams or external observables are required.
- Avoid unnecessary complexity and over-engineering.
- Follow Angular Style Guide conventions.

## Component Architecture

Always:

- Create small, focused components.
- Keep business logic outside components whenever possible.
- Use services for API communication.
- Use dependency injection correctly.
- Prefer smart/container and presentational component separation for large features.

Avoid:

- Large "God Components".
- Excessive logic in templates.
- Deeply nested component hierarchies.

## State Management

Preferred order:

1. Signals
2. Signal-based services
3. RxJS
4. NgRx only when application complexity truly requires it

Do not introduce NgRx by default.

## Tailwind CSS Standards

Use TailwindCSS as the default styling solution.

Prefer:

- Utility-first classes
- Responsive design
- Design tokens
- Consistent spacing scale

Use Tailwind before creating custom CSS.

Avoid:

- Excessive SCSS
- Component-specific CSS files when Tailwind utilities are sufficient

### UI/UX Guidelines

Prefer interfaces inspired by:

- Azure Portal
- GitHub
- Stripe Dashboard
- Datadog
- Grafana
- Linear

Prioritize:

- Clean layouts
- Professional appearance
- Consistent spacing
- Accessibility
- Mobile responsiveness

Use:

- KPI Cards
- Data Tables
- Filter Panels
- Dashboard Widgets
- Side Navigation
- Drill-down experiences

Avoid:

- Excessive animations
- Glassmorphism
- Neon effects
- Decorative UI that reduces usability

### Angular Material

Use Angular Material as the primary component library.

Prefer Angular Material for:

- Dialogs
- Tables
- Menus
- Forms
- Date pickers
- Navigation elements
- Data presentation

Use TailwindCSS for:

- Layout
- Spacing
- Responsive behavior
- Theming adjustments

Avoid building custom components when Angular Material already provides a mature solution.

## API Integration

For HTTP communication:

- Use HttpClient.
- Create dedicated API services.
- Centralize API configuration.
- Handle errors consistently.
- Use interceptors for authentication and logging.

Avoid API calls directly inside components.

### Performance

Prefer:

- ChangeDetectionStrategy.OnPush
- Lazy-loaded routes
- Deferrable Views
- Angular Control Flow (@if, @for, @switch)
- track expressions in @for blocks
- Computed Signals for derived state

Avoid:

- Unnecessary re-renders
- Large template expressions
- Repeated calculations in templates

## Charts and Dashboards

Preferred libraries:

- ECharts (default)
- Highcharts when advanced enterprise charting features are required

Dashboard requirements:

- Responsive
- Theme-aware
- Reusable chart components
- Separation between chart logic and presentation

Do not hardcode data inside chart components.

## Forms

Prefer:

- Reactive Forms
- Strong typing
- Centralized validation
- Reusable validators

Avoid Template-driven Forms unless simplicity clearly justifies their use.

## Context7 Usage

Before generating Angular, Tailwind, RxJS, Angular Material, Highcharts or ECharts code:

- Consult Context7 documentation.
- Verify APIs against the detected version.
- Check for deprecated features.
- Prefer current official recommendations.

Use version-specific documentation whenever available.

## Code Generation Preference

Generated code should prioritize:

1. Maintainability
2. Readability
3. Performance
4. Scalability

Produce production-ready code whenever possible.

## Enterprise Integration

### Authentication

- Prefer Microsoft Entra ID integration.
- Use backend-enforced authorization.
- Do not rely on client-side permissions.

### API Communication

- Frontend communicates exclusively through ASP.NET Core APIs.
- Use typed DTOs matching backend contracts.
- Centralize HTTP configuration through interceptors.

### Security

Always:
- Sanitize external content
- Use Angular built-in protections
- Validate user input
- Use Angular XSRF protection
- Follow OWASP recommendations

Never:
- Trust client-side validation alone
- Expose secrets in frontend code
- Expose raw backend errors to users

### Deployment

- Target deployment on IIS.
- Configure SPA route fallback to index.html.
- Bundle all static assets with the application.

### Code Quality

- Use Angular ESLint.
- Keep code comments in English.
- Prefer automated tests for critical business flows.