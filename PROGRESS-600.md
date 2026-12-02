# Accessicook 1.1 progress (600 recipes, appliances, staged timers)

Resume note for future runs. Branch: `accessicook-600-recipes-timers` (PR #4).

## Done
- [x] Recipe metadata for all recipes: cuisine, main appliance (method), courses, structured timing (preheat, stages, rest) in `content/metadata/recipe-meta.json`.
- [x] Browse by appliance, cuisine, and course; staged kitchen timers (preheat then cook stages, VoiceOver announcements, haptics, notifications); tests.
- [x] New original recipes in `tools/recipe_data/01..14_*.py` (273 new, 600 total). `python3 tools/build_recipes.py` validates food-safe temps, timings vs steps, no deep frying, and rebuilds JSON.
- [x] Version 1.1 for the iPhone target (Mac target stays 1.0 while Mac 1.0 (2) is in review; do not touch it).
- [x] UI audit: simulator Dynamic Type notes are logged (not failing); contrast and other audits stay strict.
- [x] TestFlight upload workflow switched to unsigned archive + signing at export (dev cert limit; never revoke certificates).

## Remaining
- [ ] CI green on PR #4, merge to main.
- [ ] Run "TestFlight upload (iOS)" on main with build number 2 (iOS 1.0 used build 1).
- [ ] Add the build to the internal TestFlight group with What to Test notes.
- [ ] Do NOT submit for App Review.
