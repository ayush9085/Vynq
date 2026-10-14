# VYNK — COMPLETE UI/UX OVERHAUL & BRAND CONSISTENCY IMPLEMENTATION SPECIFICATION

## 1. Your Role

Act as a senior product designer, UI/UX architect, Flutter engineer, React developer, and quality-assurance engineer working on **Vynk**, an existing personality-first connection and dating platform.

Your task is to conduct a comprehensive audit and implement a polished, cohesive, production-quality visual overhaul across the existing Vynk application and its marketing website.

This is an implementation task, not merely a design proposal. Inspect the repository, understand the existing application, make the changes directly in the codebase, run the available checks, and report the actual results.

Do not stop after producing recommendations, mockups, screenshots, or a list of suggested changes.

---

## 2. Product Context

Vynk is a personality-first platform designed to help people form more meaningful connections.

The product experience revolves around:

- Personality-based onboarding and discovery.
- MBTI and personality-oriented experiences.
- Compatibility between users.
- Shared interests and personal preferences.
- Contextual icebreakers that help people start conversations.
- User profiles and discovery.
- A welcoming, expressive, contemporary digital brand.
- A waitlist and campus-focused launch strategy.

The interface should communicate personality, emotional connection, trust, curiosity, and modern technology.

Vynk should feel like a carefully designed consumer product rather than a generic college project, template application, or default Flutter interface.

The interface must remain usable, accessible, consistent, and technically reliable.

## 3. Official Marketing Website — Mandatory Brand Reference

**Official Vynk website: https://vynk.space/**

Inspect the live website before implementing the redesign.

Treat the website as a primary reference for Vynk's existing brand identity. Also inspect the latest approved colour palette, visual references, logos, illustrations, fonts, and gloss/glass treatment already available in the project repository.

Study the website's:

- Logo and brand presentation.
- Primary and secondary colours.
- Gradients and colour transitions.
- Typography and font hierarchy.
- Backgrounds and surface treatments.
- Buttons, cards, borders, and corner radii.
- Shadows, highlights, gloss, and glass effects.
- Icons, illustrations, and decorative elements.
- Motion, hover states, and interaction patterns.
- Overall emotional tone and visual identity.

Use the website's existing brand identity as the foundation for the mobile application redesign.

Do not blindly reproduce the website's desktop layout inside the mobile app. Translate the same brand identity into a mobile-first interface with appropriate navigation, spacing, hierarchy, and interactions.

### Brand reference priority

Use the following order of priority:

1. Latest explicitly approved Vynk design references and brand assets in the repository.
2. Existing official brand identity visible on https://vynk.space/.
3. Existing application styles and components that already match the approved brand.
4. New design decisions required to make the experience cohesive.

If these sources conflict, inspect the differences and explain your interpretation before making a major brand-level decision.

Do not invent an unrelated palette, logo, brand personality, or visual direction.

If the website cannot be accessed, continue by inspecting the repository and report that the live reference could not be verified. Never claim to have inspected a website that you could not access.

Preserve the marketing website's existing functionality, including its waitlist, Supabase integration, Resend email integration, forms, analytics integrations, and working routes.

Do not rebuild the website unnecessarily or replace functional sections simply to make the code look different.

---

## 4. First Step: Audit the Existing Repository

Before editing anything, inspect the complete project structure and identify the existing implementation.

The known architecture may include:

- Flutter mobile application.
- FastAPI backend.
- MongoDB database.
- React and Vite marketing website.
- Supabase waitlist integration.
- Resend email functionality.

These are starting assumptions, not permission to modify every layer. Verify the actual repository before proceeding.

Inspect:

- Root-level project documentation and README files.
- Flutter entry points, routes, screens, widgets, themes, and shared components.
- Existing design tokens, assets, fonts, icons, and images.
- React/Vite pages, shared components, stylesheets, and responsive layouts.
- API clients, configuration files, and environment-variable handling.
- Authentication, onboarding, profile, discovery, matching, and chat flows.
- Existing tests, build scripts, lint rules, and analysis configurations.
- Current Git status, uncommitted changes, and active branches.
- Any approved design assets or reference files relevant to the redesign.

Create a concise internal implementation checklist before changing files.

### Critical safety rules

- Do not overwrite existing user work.
- Do not discard uncommitted changes.
- Do not perform destructive Git operations.
- Do not delete files simply because they appear unused without verifying their role.
- Do not expose secrets, API keys, credentials, tokens, or private environment values in logs or documentation.
- Do not modify database schemas or backend logic unless a genuine UI integration requirement makes the change necessary.
- Do not create a replacement application alongside the existing application.
- Work within the existing project architecture.

---

## 5. Visual Direction

Create a sophisticated, modern, expressive interface that feels recognisably Vynk.

The intended treatment combines:

- The existing Vynk brand identity.
- Clean, deliberate layouts.
- Strong typography and hierarchy.
- Thoughtful use of colour and gradients.
- Subtle glossy surfaces and glass-inspired effects.
- Smooth, restrained motion.
- Well-designed cards and profile components.
- Clear calls to action.
- Carefully designed empty, loading, success, and error states.

### Gloss and glass treatment

Use the approved gloss/glass treatment where it adds value.

Possible applications include:

- Elevated cards.
- Floating navigation elements.
- Selected tabs and controls.
- Profile highlights.
- Personality result panels.
- Compatibility indicators.
- Primary action surfaces.
- Subtle background accents.

Use glass-like effects through restrained transparency, layered surfaces, soft highlights, subtle borders, and controlled shadows where appropriate.

Do not apply glass effects indiscriminately to every element.

Avoid:

- Excessive blur that harms readability.
- Low-contrast text over translucent surfaces.
- Oversized gradients that compete with content.
- Excessive shadows and glowing borders.
- Overuse of neon effects.
- Excessive animations.
- Generic AI-generated visual motifs.
- Unnecessary decorative shapes.
- Inconsistent radii and spacing.
- Overcrowded cards.
- Tiny text and inaccessible contrast.
- Random colours introduced by individual screens.

The final product should feel cohesive and intentional, not visually noisy.

### No invented AI imagery

Do not generate or introduce AI-generated images for the redesign.

Use existing approved Vynk assets, existing project illustrations, appropriate icons, CSS/SVG treatments, or simple visual elements created directly in code.

Do not replace the existing logo with an invented logo.

Do not use random stock photography when the repository already contains appropriate approved assets.

If an essential asset is missing, use a clean, consistent fallback rather than inventing an unofficial brand asset.

---

## 6. Build a Centralised Design System

Implement or refine a shared design system rather than styling each screen independently.

### Colour tokens

Inspect the existing palette and create centralised semantic tokens for:

- Primary brand colour.
- Secondary brand colour.
- Accent colour.
- Primary background.
- Secondary background.
- Elevated surfaces.
- Primary text.
- Secondary text.
- Muted text.
- Borders and dividers.
- Success.
- Warning.
- Error.
- Information.
- Disabled controls.
- Focus and selected states.

Use the approved palette. Do not invent new brand colours without a clear reason.

Maintain readable contrast across text, controls, cards, and backgrounds.

### Typography

Create a consistent type scale for:

- Large page titles.
- Section headings.
- Card headings.
- Body text.
- Supporting text.
- Captions.
- Labels.
- Buttons.
- Numerical values and compatibility scores.

Use existing approved fonts where available. If a required font is unavailable, choose a suitable system fallback and document the decision.

Keep line heights, font weights, letter spacing, and text hierarchy consistent.

### Spacing and layout

Create reusable spacing and sizing conventions for:

- Page padding.
- Section spacing.
- Card padding.
- Element gaps.
- Input heights.
- Button heights.
- Navigation dimensions.
- Icon sizes.
- Responsive breakpoints.

Use a consistent spacing scale. Avoid arbitrary values repeated throughout the codebase.

### Shape and elevation

Standardise:

- Card radii.
- Input radii.
- Button radii.
- Modal radii.
- Border thickness.
- Shadows.
- Glass surfaces.
- Focus outlines.

### Reusable components

Where appropriate, create shared components for:

- Primary and secondary buttons.
- Text fields.
- Password fields.
- Selection chips.
- Profile cards.
- Compatibility indicators.
- Personality badges.
- Empty states.
- Loading states.
- Error states.
- Dialogs and bottom sheets.
- Navigation items.
- Section headings.
- Toasts and feedback messages.

Do not create unnecessary abstractions for one-off elements. Reuse components where it genuinely improves consistency and maintainability.

---

## 7. Flutter Application: Comprehensive UI Audit and Redesign

Inspect every existing screen and route in the Flutter application.

The following are areas to audit if they exist in the current application. Do not assume every item has already been implemented.

### A. Authentication

Redesign existing login, registration, and authentication screens.

Requirements:

- Strong visual hierarchy.
- Clear input labels and placeholders.
- Consistent text fields and buttons.
- Password visibility controls where appropriate.
- Clear validation messages.
- Loading and submission states.
- Error handling that users can understand.
- Appropriate keyboard types and autofill behaviour.
- Proper keyboard avoidance and scrolling.
- Clear navigation between login and registration.
- Consistent brand presentation.

Preserve existing authentication logic and API contracts.

Do not introduce fake authentication or bypass authentication to simplify the interface.

### B. Onboarding

Make onboarding feel engaging and easy to complete.

Requirements:

- Clear progress indicators where appropriate.
- Consistent question layouts.
- Well-designed selection cards and chips.
- Obvious selected states.
- Clear back and continue controls.
- Helpful contextual explanations.
- Proper handling of unanswered questions.
- Preservation of existing answers when navigating backwards.
- Appropriate loading and error states.
- Responsive layouts for smaller screens.

Reduce unnecessary visual clutter while preserving the existing onboarding flow and required fields.

Do not change the underlying question set or data model without a demonstrated need.

### C. Personality assessment

Give the personality assessment a polished, engaging experience.

Requirements:

- Clearly readable questions.
- Distinct answer options.
- Strong selected and unselected states.
- Progress visibility.
- Appropriate transitions between questions.
- Clear completion feedback.
- Consistent spacing and typography.
- No confusing or overly elaborate animations.

Do not imply that a machine-learning model has been trained or is powering the results unless this has been verified.

### D. Personality results

Redesign the personality result screen to make the result easy to understand and visually memorable.

Where supported by the existing data, display:

- Personality type or classification.
- A short result summary.
- Relevant personality characteristics.
- Strengths or tendencies.
- Relevant interests or preferences.
- Compatibility-related information.
- A clear next action.

Use strong visual hierarchy and restrained brand effects.

Do not invent personality scores, traits, scientific claims, or compatibility results that the backend does not provide.

### E. Home and discovery

Audit the main landing experience after login.

Requirements:

- Clear primary purpose.
- Obvious next action.
- Consistent navigation.
- Well-organised sections.
- Proper content density.
- Consistent profile-card styling.
- Appropriate empty states.
- Loading placeholders where useful.
- Helpful recovery when no results are available.

If discovery uses mock data, preserve the existing behaviour but clearly distinguish placeholder content from real user data during development and testing.

### F. User profiles

Improve profile presentation and readability.

Where supported by the existing implementation, organise:

- Profile photo or avatar.
- Display name.
- Age or other permitted profile details.
- Personality type.
- Interests.
- Biography.
- Shared interests.
- Compatibility information.
- Actions to connect, like, pass, or view more.

Avoid showing fields that are unavailable or inappropriate.

Ensure text wraps correctly and long biographies do not break layouts.

Do not fabricate real users, profile attributes, or compatibility scores.

### G. Matching and compatibility

Design matching-related interfaces around clarity and trust.

Where supported by actual data, make compatibility information easy to interpret.

Use consistent visual components for:

- Compatibility scores.
- Personality indicators.
- Shared interests.
- Match explanations.
- Relevant contextual details.
- Connection actions.

Do not present heuristic or placeholder scores as scientifically validated predictions.

Do not describe a deterministic baseline as a trained machine-learning model.

Preserve the current matching implementation and API contracts.

### H. Icebreakers

Make conversation starters feel contextual, approachable, and easy to use.

Requirements:

- Readable text.
- Clear distinction between suggestions.
- Easy-to-understand actions.
- Copy or use actions where supported.
- Loading and error states where applicable.
- Appropriate layout for longer suggestions.

Do not invent backend capabilities or claim suggestions are generated by a model if the current implementation uses deterministic logic or placeholders.

### I. Chat and messaging

Audit the existing chat interface carefully.

Improve:

- Message bubble styling.
- Sender and receiver distinction.
- Spacing between messages.
- Timestamps where available.
- Composer and send button.
- Keyboard behaviour.
- Scrolling.
- Loading indicators.
- Empty conversation states.
- Sending and error states.
- Responsive layouts.

Preserve existing backend endpoints and message models.

**Important:** A visually redesigned chat screen is not the same as a functioning chat integration.

If the UI is currently disconnected from the backend, identify that gap. Connect it only if the existing API and application architecture support a safe, straightforward integration. Do not fake successful message delivery.

### J. Likes, swipes, and connections

Audit the existing interaction flow.

Ensure:

- Actions are visually clear.
- Buttons have appropriate disabled and loading states.
- Success and failure feedback is understandable.
- Accidental actions are handled sensibly.
- The UI accurately reflects persisted state when persistence exists.

If swipes or likes are not persisted, do not pretend they are saved. Record this as a remaining functional limitation.

Do not change backend persistence logic merely to make the UI appear complete.

### K. Profile editing and settings

Where these screens exist, improve:

- Form layouts.
- Save and cancel actions.
- Validation.
- Unsaved-change behaviour.
- Error messages.
- Loading and success feedback.
- Account settings.
- Privacy-related controls.
- Logout confirmation where appropriate.

If profile editing is currently UI-only, document that limitation instead of presenting unsaved changes as permanent.

### L. Gamification, missions, and progress

If gamification screens exist, make them consistent with the rest of the product.

Improve progress indicators, cards, badges, task states, and completion feedback.

Preserve existing functionality and data structures.

Do not represent static missions or mock notifications as live, server-backed functionality.

### M. Compatibility calculator

If a compatibility calculator exists, align it with the design system.

Ensure:

- Clear input selection.
- Accessible controls.
- Readable results.
- Proper validation.
- Clear explanation of the displayed result.
- Honest representation of the underlying calculation.

Do not label a rule-based calculation as machine-learning-powered.

### N. Notifications and alerts

Audit any notification interface that exists.

Improve visual hierarchy, timestamps, unread states, empty states, and navigation.

If notifications are mocked, retain that distinction and document it. Do not invent a notification service.

### O. Common states across all screens

Every relevant screen should handle:

- Loading.
- Empty data.
- API errors.
- Invalid input.
- Successful actions.
- Disabled controls.
- Long text.
- Missing images.
- Expired or unavailable sessions where relevant.
- Offline or failed requests where supported.

Do not leave raw exceptions, unhandled overflow errors, or confusing blank screens in the primary user journey.

---

## 8. Navigation and Interaction Consistency

Audit the navigation architecture and improve consistency without breaking established routes.

Requirements:

- Clear active navigation states.
- Predictable back behaviour.
- No unnecessary duplicate routes.
- No dead-end screens.
- Appropriate modal and bottom-sheet behaviour.
- Consistent transitions.
- No accidental loss of form data.
- Clear navigation after major actions.

Do not redesign the navigation structure from scratch unless the current structure demonstrably prevents a usable experience.

Preserve deep links and existing navigation contracts where applicable.

---

## 9. React/Vite Marketing Website

The marketing website at **https://vynk.space/** is part of the same brand experience.

Inspect its current implementation and align it with the approved Vynk visual identity.

Audit the website's:

- Main navigation.
- Hero section.
- Primary calls to action.
- Brand typography.
- Backgrounds and gradients.
- Buttons and cards.
- Waitlist form.
- Responsive layouts.
- Footer.
- Mobile navigation.
- Loading and error states.
- Accessibility.
- Existing routes and integrations.

### Website requirements

- Preserve the existing copy unless a genuine usability issue requires a minimal improvement.
- Preserve the existing logo and brand assets.
- Maintain the existing waitlist workflow.
- Preserve Supabase integration.
- Preserve Resend email functionality.
- Preserve existing environment configuration.
- Do not introduce fake waitlist counts or artificial social-proof metrics.
- Do not hardcode inflated registration totals.
- Do not remove existing functional sections unnecessarily.
- Ensure the website works on mobile, tablet, and desktop.
- Keep spacing, typography, colours, and interactive states consistent with the mobile app.

If the website already has a working, approved visual direction, refine it instead of replacing it.

If the website has visual inconsistencies, fix them using the central brand system.

---

## 10. API Integration and Data Integrity

The redesign must preserve the existing application architecture and real functionality.

Before changing any API-related code, inspect how the frontend communicates with the backend.

Requirements:

- Preserve API endpoint paths and request/response formats.
- Preserve authentication behaviour.
- Preserve existing user and profile models.
- Preserve database relationships.
- Preserve working waitlist integrations.
- Preserve environment-variable handling.
- Do not expose credentials.
- Do not replace real data with static arrays.
- Do not fabricate successful API responses.
- Do not silently swallow API errors.
- Do not change business logic just to accommodate a visual design.

### Configuration checks

Inspect any hardcoded API base URLs, including local-development addresses such as `http://localhost:8000`.

Determine whether they are appropriate for the current development setup.

If configuration needs improvement, use the existing configuration conventions or introduce a minimal environment-based configuration approach that fits the project.

Do not invent production URLs or deploy the backend without authorisation.

Document any environment-specific limitations that prevent a real end-to-end test.

### Existing implementation gaps

The repository may contain incomplete integrations, including chat, profile editing, swipe persistence, analytics, notifications, or monetisation.

Verify each gap before acting.

Separate issues into:

1. Visual/UI issues that can be fixed in this task.
2. Straightforward integration issues that can safely be completed within the existing architecture.
3. Backend or data-model issues that should remain outside the scope of a UI overhaul.
4. Deployment or infrastructure issues requiring separate work.

Do not conceal known gaps behind a polished interface.

---

## 11. Personality Engine and Machine-Learning Claims

Vynk's intended compatibility engine may use a large dataset of approximately 3.2 million rows.

The existence of a dataset does not mean a model has been trained.

Inspect the current implementation and accurately distinguish between:

- Existing deterministic personality logic.
- Existing compatibility heuristics or rule-based calculations.
- Dataset preparation.
- Model training.
- Model evaluation.
- Model inference integration.

Do not train a model as part of this UI redesign unless explicitly instructed to do so.

Do not invent training results, evaluation metrics, accuracy figures, scientific validation, or model capabilities.

The UI must accurately reflect what the existing implementation actually does.

If the current result is produced by deterministic logic, do not market it in the interface as a trained ML prediction.

---

## 12. Accessibility and Responsive Design

The redesign must work across realistic device sizes and input conditions.

Check:

- Small mobile screens.
- Larger mobile screens.
- Tablet layouts where supported.
- Responsive website breakpoints.
- Keyboard visibility.
- Text scaling.
- Long text.
- Safe areas and system insets.
- Touch target sizes.
- Contrast.
- Focus indicators.
- Screen-reader labels where applicable.
- Form validation feedback.
- Horizontal and vertical overflow.
- Image loading and fallback behaviour.

Avoid layouts that only look good on one development device.

Use the framework's existing responsive conventions.

Do not sacrifice usability for visual effects.

---

## 13. Motion and Microinteractions

Use motion selectively to improve feedback and perceived quality.

Appropriate uses include:

- Selection feedback.
- Screen transitions.
- Button press states.
- Loading indicators.
- Card transitions.
- Compatibility-result reveals.
- Success feedback.
- Subtle navigation transitions.

Motion must be:

- Fast enough to keep the interface responsive.
- Consistent.
- Purposeful.
- Subtle.
- Compatible with the existing navigation and testing setup.

Avoid long blocking animations, constant floating effects, excessive parallax, and animations that make controls difficult to use.

Respect reduced-motion preferences where supported.

Pay particular attention to timers and animation controllers so they do not cause test failures, resource leaks, or pending-animation issues.

---

## 14. Performance and Code Quality

The redesigned application should remain maintainable and responsive.

Requirements:

- Reuse shared components.
- Avoid unnecessary rebuilds.
- Avoid expensive effects on frequently rendered widgets.
- Optimise large lists where necessary.
- Dispose of controllers and animation resources correctly.
- Avoid duplicate style definitions.
- Remove unused imports and genuinely obsolete code where safe.
- Preserve existing project conventions.
- Avoid adding large dependencies without a clear need.
- Do not disable lint rules just to obtain a clean result.
- Do not silence errors that indicate genuine problems.

Do not introduce a large design-system dependency if the existing framework can support the required implementation cleanly.

---

## 15. Testing and Verification

After implementing the redesign, run the relevant checks available in the repository.

### Flutter

Where supported, run:

- Flutter dependency and environment checks.
- Static analysis.
- Existing unit tests.
- Existing widget tests.
- Relevant build checks.

Inspect and address issues caused by your changes.

If an existing test fails for a reason unrelated to the redesign, identify the reason accurately rather than falsely claiming success.

### React/Vite website

Where supported, run:

- The production build.
- Existing lint checks.
- Existing tests.
- Type checks if configured.

Verify that the website still builds and that existing integrations remain intact.

### Integration checks

Test the available primary user journey:

1. Open the application.
2. Register or log in using the existing supported flow.
3. Complete onboarding.
4. Complete the personality assessment.
5. View the personality result.
6. Navigate to discovery or matching.
7. View compatibility information and icebreakers where supported.
8. Open the chat interface if available.
9. Navigate back without broken routes or unexpected data loss.

Use existing development infrastructure and test accounts where appropriate.

Do not use real users' private data unnecessarily.

If a live backend is unavailable, distinguish static UI verification from real integration testing.

### Visual verification

Where the environment permits, inspect actual rendered screens or screenshots.

Check for:

- Overflow.
- Misaligned elements.
- Inconsistent spacing.
- Incorrect colours.
- Broken images.
- Unreadable text.
- Unintended transparent surfaces.
- Navigation issues.
- Poor keyboard behaviour.
- Broken small-screen layouts.

Do not claim to have visually tested screens that you did not actually render or inspect.

---

## 16. Implementation Workflow

Follow this sequence.

### Phase 1 — Audit

Inspect the repository, existing brand references, routes, screens, shared components, integrations, and test setup.

Identify the current design system and the most important visual inconsistencies.

### Phase 2 — Establish the brand system

Inspect https://vynk.space/ and the approved assets.

Create or refine centralised design tokens and reusable components based on the existing Vynk identity.

### Phase 3 — Redesign the critical user journey

Prioritise:

1. Authentication.
2. Onboarding.
3. Personality assessment.
4. Personality results.
5. Home and discovery.
6. Matching and compatibility.
7. Icebreakers.
8. Chat presentation.

Ensure the complete journey feels like one cohesive product.

### Phase 4 — Redesign remaining screens

Apply the same design system to profiles, settings, likes, missions, notifications, compatibility tools, and other existing screens.

### Phase 5 — Align the marketing website

Refine the React/Vite website to match the approved brand identity while preserving the existing waitlist and all working integrations.

### Phase 6 — Verify

Run analysis, tests, and builds. Fix regressions introduced by the changes. Inspect rendered screens where possible.

### Phase 7 — Report

Provide an accurate implementation report using the format specified below.

---

## 17. Deadline-Aware Prioritisation

The application is being prepared for an upcoming startup evaluation and demonstration.

Prioritise the work that will have the greatest impact on the actual demo.

### P0 — Must complete first

- Establish a consistent brand palette and typography.
- Fix major layout and overflow problems.
- Polish authentication and onboarding.
- Polish the personality assessment and results screen.
- Polish the home/discovery and matching experience.
- Ensure primary navigation works.
- Ensure the main journey does not crash.
- Preserve working backend integrations.
- Confirm the application and website can build.

### P1 — Complete if time permits

- Improve chat presentation.
- Refine profiles and settings.
- Improve empty, loading, and error states.
- Refine animations and microinteractions.
- Align remaining website sections.
- Improve smaller-screen layouts.

### P2 — Document separately if out of scope

- New backend features.
- New persistence mechanisms.
- Training the intended ML model.
- Large database migrations.
- New production infrastructure.
- New monetisation systems.
- Unverified analytics or notification integrations.

Do not attempt a risky architectural rewrite immediately before the evaluation.

A polished, coherent, reliable primary journey is more valuable than a broad redesign that leaves the application broken.

---

## 18. Strict Rules

1. Implement the changes directly in the existing repository.
2. Do not stop after writing a plan.
3. Do not replace the application with a new project.
4. Do not invent an unrelated brand identity.
5. Inspect the approved palette and design references before selecting colours.
6. Use https://vynk.space/ as an official brand reference.
7. Do not introduce AI-generated images.
8. Do not break existing APIs, authentication, database models, or working integrations.
9. Do not inflate waitlist numbers or fabricate social proof.
10. Do not claim the ML model is trained unless verified.
11. Do not turn mock features into fake claims of live functionality.
12. Do not hardcode secrets or production credentials.
13. Do not delete user work or overwrite uncommitted changes.
14. Do not hide test failures or disable checks to make the project appear successful.
15. Do not claim builds, tests, or visual checks passed unless they were actually executed.
16. Do not add unrelated features.
17. Keep changes focused, maintainable, and reversible.
18. If a required asset or configuration is missing, use a safe fallback and document the limitation.
19. If an issue requires a major backend change, document it instead of introducing an unsafe workaround.
20. After each major implementation phase, check for regressions before proceeding.

---

## 19. Final Deliverables

At the end, provide a concise but detailed implementation report with these sections.

### A. Summary

Explain the major changes made to the Vynk app and marketing website.

### B. Design system

List the centralised tokens, shared components, typography, and surface treatments introduced or improved.

### C. Screens updated

List the actual screens and routes modified.

Do not list screens as completed if they were not changed.

### D. Website changes

Explain the actual changes made to https://vynk.space/ through the repository, including confirmation that existing integrations were preserved.

Do not claim that a live deployment was completed unless it actually was.

### E. Functionality preserved

Identify the existing functionality and integrations that remained intact.

### F. Tests and builds

For each check, state one of:

- Passed.
- Failed.
- Not run.
- Blocked by environment.

Include relevant errors and limitations.

### G. Remaining issues

List unresolved UI bugs, disconnected integrations, mock functionality, backend requirements, or deployment blockers.

### H. Files changed

List the most important modified and newly created files.

### I. Demo readiness

Give an honest assessment of whether the primary demonstration journey is ready, partially ready, or blocked, with concrete reasons.

### J. Recommended next steps

Provide the three most important remaining actions, ordered by priority.

---

## 20. Final Instruction

Begin by inspecting the repository and approved brand references, including **https://vynk.space/**.

Then implement the redesign in the existing codebase.

Make deliberate design decisions based on the real Vynk identity. Prioritise consistency, readability, polish, and reliability over unnecessary visual complexity.

Preserve existing functionality and user work. Verify every important claim through actual checks.

**The final result should feel like one cohesive, polished Vynk product across mobile and web—not a collection of independently styled screens.**

Start the audit and implementation now.