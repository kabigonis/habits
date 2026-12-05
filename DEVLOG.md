# Habits dev log

## Day 1 (2026-12-05)
- Step 1: Flutter project, MIT licence, GitHub Actions workflow (generates Android folder, builds debug APK).
- Step 2: light/dark theme following the system, home list with a 5-day checkmark grid (newest day first), tap a cell to toggle.
- Step 3: habit model + local storage (shared_preferences JSON), add habit dialog (name, question, colour, times per week), delete from detail screen.
- Step 4: habit strength score (exponential smoothing, half-life scaled by frequency) with an overview card: score, month change, year change, total.
- Step 5: detail screen with score line chart, monthly history bars and a 15-week calendar.
- Not done: see Day 2 and the roadmap below.
- Not compiled locally; the first Actions run is the first build check.

## Day 2 (2026-12-05)
- Roadmap step 1 done: day columns adapt to screen width (3 to 40 columns), pure black dark theme toggle in the menu, saved locally.
- Roadmap step 2 done: Yes/No vs Measurable habit types (target and unit). Measurable cells show the number with the unit under it; tapping opens a number entry. A day counts as done when the value reaches the target.
- Roadmap step 3 done: colour picker grid (16 colours) and edit habit from the detail screen.
- Not compiled locally; check the Actions build.

## Roadmap (remaining)
4. Frequency options beyond times per week
5. Streaks (best streaks bars) and frequency section
6. Week/Month/Year selector on charts
7. Multi-select with archive and delete
8. Reminders with a clock time picker
9. Settings screen (skip days, reverse days, first day of week, disable animations)
10. CSV and backup export
11. Own features
