# Habits dev log

## Day 1 (2026-12-05)
- Step 1: Flutter project, MIT licence, GitHub Actions workflow (generates Android folder, builds debug APK).
- Step 2: light/dark theme following the system, home list with a 5-day checkmark grid (newest day first), tap a cell to toggle.
- Step 3: habit model + local storage (shared_preferences JSON), add habit dialog (name, question, colour, times per week), delete from detail screen.
- Step 4: habit strength score (exponential smoothing, half-life scaled by frequency) with an overview card: score, month change, year change, total.
- Step 5: detail screen with score line chart, monthly history bars and a 15-week calendar.
- Not done: 6 streaks, 7 edit habit, 8 reminders, 9 widgets, 10 CSV export, 11 own features (work tasks, visual extras).
- Not compiled locally; the first Actions run is the first build check.
