# HydroTrack+ · Smart Goal

**Chong Yu Ming** · UI/UX Designer · [W12-UI-01 · #57](https://github.com/python2upm/hydrotrack/issues/57)

[Open the interactive wireframe](smart-goal.html) in a browser from the local checkout. It runs offline with sample data. Choose **Reset demo** to start as a free user, or use the six numbered states to inspect a particular screen. Changing the appearance or unit keeps the current adjustment preview.

![Smart Goal wireframe showing discovery, simulated upgrade, adjustments and the updated dashboard](smart-goal.png)

## What happens when someone taps Smart Goal?

| Entry | Free plan | HydroTrack+ |
| --- | --- | --- |
| Today → Smart Goal | Show upgrade. On success, return to Today with an unlocked card. Tap again to edit. | Open today's adjustments. |
| Daily goal → Smart Goal | Show upgrade. **Not now** returns to Daily goal. On success, open adjustments. | Open adjustments without saving edits to the base goal. |
| You → HydroTrack+ | Open the same upgrade sheet. | Open adjustments or choose **Switch to free plan** to remove the boosts. |

The unlock sheet explains that no payment is taken. The prototype simulates a failed first attempt so the reviewer can try **Retry unlock**. In the app, show this error only when the save fails. Keep the controls disabled while saving. A canceled sheet leaves the stored goal unchanged.

## Adjustment states

| State | Expected response |
| --- | --- |
| Nothing selected | Show the base goal and “No adjustments today” on Today. |
| Exercise on | Show a minutes field. Require a positive whole number. Keep the sheet open and show “Enter a duration above 0.” for invalid input. |
| Preview | Start with the base target. Add 350 ml per 30 minutes, prorated to the minute and rounded to whole ml. Add 500 ml if hot weather is on. Display amounts in the selected unit. |
| Above 4,000 ml | Show the caution and leave **Apply** available. |
| Above 10,000 ml | Cap the displayed target at 10,000 ml. The preview badge shows only the increase that fits below the cap. |
| Apply | Confirm today’s target. Refresh the card, progress, remaining amount, mascot and goal state. Re-evaluate reminders. Keep the recorded intake and the base goal. |
| Midnight or return to free | Remove both adjustments. At midnight, start a new day and preserve the previous day’s final target in history. |

**Worked example.** A 2,000 ml base plus 45 minutes of exercise (525 ml) and hot weather (500 ml) gives a 3,025 ml target. With 1,250 ml logged, Today shows 41% and 1,775 ml remaining.

The prototype focuses on Smart Goal. Other controls such as the quick-add amounts and unrelated tabs give screen context. [#55](https://github.com/python2upm/hydrotrack/issues/55) covers the feature screens and state handling. [#56](https://github.com/python2upm/hydrotrack/issues/56) covers persistence. See the [FR-7 data mapping](../database/requirements_table.md) for the plan and daily adjustments.

## Core screen design

These captures show the Flutter widgets on a 390 × 844 logical-pixel canvas with sample data. The wireframe above describes the target feature flow for the frontend handoff.

| Sign in | Today | Add water |
| --- | --- | --- |
| ![Sign in form](screens/login.png) | ![Daily progress and quick-add controls](screens/today.png) | ![Add water sheet](screens/water.png) |

| Insights | Reminders | You |
| --- | --- | --- |
| ![Weekly chart and summary cards](screens/insights.png) | ![Reminder settings in dark mode](screens/reminders.png) | ![Profile and preferences in dark mode](screens/you.png) |

### Shared styles

Use [AppTheme and AppLayout](../../lib/theme/app_theme.dart) for the following roles.

| Role | Light | Dark |
| --- | --- | --- |
| Canvas / surface | `#F5F7FB` / `#FFFFFF` | `#0C0F16` / `#151A24` |
| Primary / on primary | `#0A58F6` / `#FFFFFF` | `#91B5FF` / `#062555` |
| Text / supporting text | `#0F172A` / `#52637B` | `#F8FAFC` / `#AFBDD3` |
| Success / caution / error | `#00694B` / `#874600` / `#B42318` | `#62E1B4` / `#FFC66D` / `#FFB4AB` |

- Use 20 dp horizontal screen margins, 16 dp card padding, 20 dp between sections and 8 dp below section titles.
- Use 20 dp card corners, 14 dp input and action corners, and 24 dp top corners on sheets.
- Use 26 sp for screen titles, 20 sp for sheet titles, 16 sp for sections, 14 sp for body and actions, and 13 sp for supporting text.
- Keep a text label beside status colors. Let controls wrap and sheets scroll when the keyboard or larger text reduces space.

[Widget tests](../../test/design_system_test.dart) cover theme contrast, a 320 dp phone with larger text, the keyboard, centered navigation and the capped preview.
