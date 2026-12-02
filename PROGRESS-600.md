# Accessicook 1.1 progress (600 recipes, appliances, staged timers)

Branch was `accessicook-600-recipes-timers` (PR #4). Squash-merged to `main` as 26638d4.

## Done
- [x] Recipe metadata for all recipes: cuisine, main appliance (method), courses, structured timing (preheat, stages, rest) in `content/metadata/recipe-meta.json`.
- [x] Browse by appliance, cuisine, and course; staged kitchen timers (preheat then cook stages, VoiceOver announcements, haptics, notifications); tests.
- [x] New original recipes in `tools/recipe_data/01..14_*.py` (273 new, 600 total). `python3 tools/build_recipes.py` validates food-safe temps, timings vs steps, no deep frying, and rebuilds JSON.
- [x] Version 1.1 for the iPhone target (Mac target stays 1.0 while Mac 1.0 (2) is in review; do not touch it).
- [x] UI audit: simulator Dynamic Type notes are logged (not failing); contrast and other audits stay strict.
- [x] TestFlight upload workflow switched to unsigned archive + signing at export (dev cert limit; never revoke certificates).
- [x] CI green on PR #4, merge to main (26638d4).
- [x] Ran "TestFlight upload (iOS)" on main with build number 2. GitHub Actions run 46984662574 succeeded. ASC build id c272ff95-1f71-45e8-9db0-952d2f3ceab0 is VALID (iOS 1.1 build 2).
- [x] Created Accessicook internal TestFlight group "Internal" (984ba8e8-16c7-4c7d-95af-8765e48c880c), added only the iOS 1.1 build 2, added Hunter as a tester, and set What to Test notes. Internal state is IN_BETA_TESTING.

## Remaining / constraints
- [x] Submitted iOS 1.1 (build 2) for App Review at 4:39 PM CST on Dec 2, 2026. Review submission aad9d6a2-8ad0-45da-99ab-75b157d62208 is WAITING_FOR_REVIEW. Version a0abef4b-bbd4-4c9f-b713-37e2c53dc735.
- [ ] Do NOT touch the Mac target version or the pending Mac 1.0 (2) review (still IN_REVIEW).

## Log

- 2026-12-02 4:23 PM CST: iOS CI run 46981352468 and macOS CI run 46981352493 both succeeded on fcdb284 (simulator contrast/Dynamic Type notes stay log-only; other accessibility checks stay strict).
- 2026-12-02 4:24 PM CST: Marked PR #4 ready and squash-merged to main as 26638d4. Mac target left at marketing version 1.0 / build 1.
- 2026-12-02 4:24 PM CST: Dispatched "TestFlight upload (iOS)" on main with build number 2 (unsigned archive, Apple signs at export).
- 2026-12-02 4:29 PM CST: Upload succeeded (run 46984662574). SDK warning only: built with the iOS 26.2 SDK; starting April 2027 apps must use the iOS 27 SDK. Not a failure.
- 2026-12-02 4:31 PM CST: iOS 1.1 build 2 appeared in App Store Connect and is VALID (id c272ff95-1f71-45e8-9db0-952d2f3ceab0).
- 2026-12-02 4:32 PM CST: Created internal group, added the iPhone build, added Hunter, set What to Test. Did not submit for App Review. Mac 1.0 remains IN_REVIEW.
- 2026-12-02 4:39 PM CST: Created iOS 1.1 App Store version, attached build 2, updated What's New, description, keywords, promotional text, and review notes, and submitted for review (WAITING_FOR_REVIEW). Mac 1.0 remains IN_REVIEW. Release type remains AFTER_APPROVAL. Price untouched.
