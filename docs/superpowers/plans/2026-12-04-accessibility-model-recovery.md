# Accessibility and model recovery implementation plan

> For agentic workers: execute task by task with superpowers:executing-plans.

**Goal:** Complete the fixes approved after the 2026-12-04 Apple design audit.
**Spec:** `docs/release/1.2-build55-reconsideration/design-review-2026-12-04.md` (user approved proceeding).
**Architecture:** Keep Flutter, existing navigation, source selection and original launch animation. Honor system text scaling and adapt constrained content. Keep model storage/download service intact; expose its failures with recoverable page states.
**Tech stack:** Flutter/Dart, generated ARB localizations, existing widget tests and device capture tooling.

## Global constraints

- Preserve manual photo selection, current startup animation, and existing user Xcode changes.
- No new dependencies or API-domain changes. No App Store resubmission or external messages in this change.
- Use decimal MB consistently for model sizes; distinguish optional downloaded Enhanced model from bundled base processing.
- Capture real results only; don't fabricate model quality or claim iPad/device testing without evidence.

## Review focus

- Large text and narrow screens: primary labels/actions remain readable and operable.
- Storage unavailable at opening: show failure, disable download, offer working retry.
- Retry resolves storage access: restore normal missing/ready state without stale error.
- Deletion fails or page closes while awaiting confirmation: no unhandled error or invalid setState.
- Download failure/partial file: keep retry/resume and Wi-Fi behavior working.

## Task 1 — System text and constrained layouts

- [x] Add regression test proving production app honors 200% scaling; run RED.
- [x] Remove global scaler clamp; add 200% bilingual narrow-screen tests for home, finder and model pages; adapt only constraints that fail.
- [x] Run focused tests, confirm primary actions and labels remain accessible.

Files: `lib/main.dart`, constrained pages identified by tests; `test/accessibility_text_test.dart`.

## Task 2 — Model page recovery and size display

- [x] Add failure/retry tests via native path-provider boundary and real temporary storage; run RED.
- [x] Render loading/access failure/retry, protect async lifecycle and expose deletion failures.
- [x] Use decimal MB and bilingual clear error messages. Verify missing, ready and retry paths.

Files: `lib/pages/embedding_model_page.dart`, `lib/l10n/app_{en,zh}.arb`, generated localization files; `test/embedding_model_page_test.dart`.

## Task 3 — Release evidence and verification

- [x] Correct local review-note model description and remove unsupported competitive claims.
- [ ] Inspect capture pipeline and available devices; update evidence to match actual model results where executable.
- [x] Run analyzer and project suite sequentially, inspect resulting UI screenshots, document actual device/platform limits.
- [x] Review scoped diff, preserve unrelated files, record final verification and outstanding external review status.

## Execution log

- 2026-12-04: plan written against approved audit; executing inline in existing checkout, preserving user changes.
- Ruling: retain existing checkout and preserve local Xcode configuration; put this change on `codex/apple-design-fixes-20261204`. No main merge or remote publication. Cost: requires explicit integration later.
- Task 1: RED→GREEN for global scaling and Home label truncation; expanded 200% matrix exposed a real custom dropdown overflow, fixed with `isExpanded` and verified.
- Task 2: loading/access/retry, decimal MB and deletion failures RED→GREEN. Real HTTP interruption/resume coverage added; full suite 260/260.
- Ruling: remove nonfunctional Wi-Fi-only UI rather than imply a network guarantee; keep download capability and honest Wi-Fi guidance. Cost: no Wi-Fi enforcement until implemented separately.
- Final review: fresh read-only reviewer found no Critical/Important regression; direct download recovery coverage minor addressed by loopback widget verification.
- Task 3: bilingual draft copy, capture instructions and engineering images ready. Native capture/installation remains incomplete: iPhone Mirroring unavailable, Simulator app absent, ONNX Runtime download TLS mismatch. Do not bypass TLS or claim device acceptance.
- Follow-up: pinned original 1.30.0 local SDK/specs with 97 file/link entries, added verified atomic offline-cache preparation and Podfile integration. Five Python tests RED→GREEN; pod install and App Store IPA export succeeded. Codesign/profile/version verified; source and model versions unchanged. Fresh native-build reviewer found no actionable findings. Native capture/device installation remains a separate incomplete step.
- Artifact follow-up: first export lacked the Dart FFI entry point, while build55 exported it. Added explicit linker preservation and non-global archive stripping. Actual Mach-O export check RED→GREEN; final archive and final signed IPA both export OrtGetApiBase. Superseded diagnostic package removed from release candidate folder; candidate SHA/metadata updated. This remains short of device inference acceptance.
