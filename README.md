# 💧 HydroTrack: Smart Hydration Tracking & Wellness Management App

**Course:** SSW3401 Mobile Application Development (Semester 1, 2026/2027)
**Institution:** Faculty of Computer Science and Information Technology, Universiti Putra Malaysia (UPM)
**Supervisor:** Ts. Dr. Muhammad Sufri bin Muhammad
**Team:** Group 2

---

## 📖 Overview

**HydroTrack** is an Android app that helps people monitor their daily water intake, stay on track with a hydration goal and build a lasting drinking habit. It is designed mainly for university students, and also for working professionals, health-conscious people and fitness enthusiasts. HydroTrack keeps logging quick, shows progress visually, and sends smart local reminders.

> HydroTrack is for general self-tracking only. It does not give medical advice.

---

## 🎯 Problem Statement & Objectives

Many people do not drink enough water because they are busy, forget, or find tracking inconvenient. Poor hydration can lead to tiredness, reduced concentration and headaches.

**Objectives**
1. **Fast logging:** set a daily goal and log water in about **3 taps**, or by **holding the bottle icon** to fill it.
2. **Clear progress:** show daily progress in real time, and weekly history in a chart.
3. **Habit building:** send customizable local notifications that encourage regular drinking.
4. **Engagement:** keep users coming back with streaks, badges and an adaptive Smart Goal.

---

## ✨ Key Features

### Core features (free)
- **Hydration goal:** enter and update a daily goal (500–10,000 ml), in ml or oz.
- **Log and edit intake (full CRUD):** quick-add buttons, hold-the-bottle logging, custom amounts, edit and delete.
- **Daily progress:** live progress bar, amount consumed and amount remaining.
- **Reminders:** time-based or every-few-hours local notifications, **Quiet Hours**, vibration-only alerts, and quick-log or reply actions from the notification.
- **Intake history:** daily totals compared with each day's goal, shown in a chart and a list.
- **Local accounts:** register, log in and log out on the device, with hashed passwords.

### Supporting features
- **Streaks and badges (free):** count consecutive days the goal was met, with badges at 3, 7 and 30 days.
- **Weekly insights (free):** average daily intake, days the goal was met, and best day.
- **Water-drop mascot (free):** reacts to your progress (Thirsty, Okay, Almost There, Happy).

### HydroTrack+ (premium tier)
- **Smart Hydration Goal:** add exercise and hot-weather adjustments on top of the base goal, for the current day only.
- The upgrade is **simulated** in this project (no real payment), and the plan is saved on the device.
- *Future enhancements:* advanced weekly insights and mascot customization.

---

## 🛠️ Tech Stack

| Category | Technology |
| :--- | :--- |
| Framework | Flutter (Dart), Android |
| Local database | SQLite via `sqflite` |
| State management | Provider |
| Authentication | Local accounts with salted, hashed passwords |
| Mobile capability | `flutter_local_notifications` (local notifications, vibration) |
| Charts and visuals | `fl_chart`, Flutter `CustomPainter` |
| Version control and planning | GitHub, GitHub Projects (Kanban board, 1-week iterations) |

---

## 📱 Screens

See the [Smart Goal wireframe and core screen designs](docs/design/README.md) for the interactive preview, Flutter screenshots and shared styles.

The app has six screens with consistent navigation:

| Screen | Purpose |
| :--- | :--- |
| Login / Register | Local account creation and login |
| Home | Daily progress, hold-the-bottle logging, quick-add buttons, mascot, streak, today's log |
| Log Intake | Add a custom amount, edit or delete an entry |
| History | Weekly chart, chronological records and weekly insights |
| Reminders / Settings | Reminder schedule, active hours (Quiet Hours), alert options |
| Profile | Daily goal, units, theme, streaks, badges, HydroTrack+ |

---

## 🗄️ Database

HydroTrack stores everything on the device in a single SQLite database (10 tables). There is no backend server.

| Item | Location |
| :--- | :--- |
| SQL schema | [`db/hydrotrack_schema.sql`](db/hydrotrack_schema.sql) |
| ERD | [`docs/database/ERD.png`](docs/database/ERD.png) | 
| Design overview | [`docs/database/database_design.md`](docs/database/database_design.md) |
| Data dictionary | [`docs/database/data_dictionary.md`](docs/database/data_dictionary.md) |
| Requirements to tables | [`docs/database/requirements_to_tables.md`](docs/database/requirements_to_tables.md) |

**Conventions:** volumes are stored in ml, dates as `yyyy-MM-dd` text, timestamps as ISO 8601, and all queries are parameterized. Foreign keys must be enabled with `PRAGMA foreign_keys = ON` (in `sqflite`, use `onConfigure`).

The database is created automatically the first time the app runs, so no manual setup is needed.

---

## 🚀 Getting Started

### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (latest stable)
- Android Studio, or VS Code with the Flutter and Dart plugins
- An Android emulator or a physical Android device (USB debugging on)
- In Android Studio's **SDK Manager**:
  - **SDK Platforms:** install **Android API 37** (required by `flutter_local_notifications`)
  - **SDK Tools:** update **Android SDK Command-line Tools** to the latest version

Run `flutter doctor` and fix any red items before continuing.

### Installation
```bash
# 1. Clone the repository
git clone https://github.com/python2upm/hydrotask.git
cd hydrotask

# 2. Install dependencies
flutter pub get

# 3. Check that a device or emulator is connected
flutter devices

# 4. Run the app
flutter run
```

### Build an APK (optional)
```bash
flutter build apk --release
```
The APK is created at `build/app/outputs/flutter-apk/app-release.apk`.

### Troubleshooting
| Problem | Fix |
| :--- | :--- |
| "No supported devices connected" | Start an emulator or connect a phone, then run `flutter devices` |
| Build fails with "requires Android SDK 37" | Install Android API 37 in SDK Manager, and pull the latest `android/app/build.gradle.kts` |
| Android licence error | Run `flutter doctor --android-licenses` and accept all |
| Strange build errors after pulling | Run `flutter clean`, then `flutter pub get` |

---

## 🤝 Team Workflow

- Work in a **branch** per task (for example `database-design`), and open a **pull request** into `main`.
- Link each pull request to its Kanban card (for example `Closes #12`) so the card moves to Done when it is merged.
- Do not commit generated folders (`build/`, `.dart_tool/`) or secret keys.
- Use `git pull` before you start work each day.

---

## 👥 Project Team (Group 2)

| No. | Name | Email | Role | LinkedIn |
| :-: | :--- | :--- | :--- | :--- |
| 1 | **Qistyn Nur Aneesa Mohd Zamri** | 229922@student.upm.edu.my | Project Leader | – |
| 2 | **Chong Yu Ming** | 228714@student.upm.edu.my | UI/UX Designer | – |
| 3 | **Shawn Song-Yang Hee** | 227845@student.upm.edu.my | Frontend Developer | [linkedin.com/in/shawnhee](https://www.linkedin.com/in/shawnhee) |
| 4 | **Poh Kok Hao** | 229099@student.upm.edu.my | Data / Backend Developer | [linkedin.com/in/jason-poh-kok-hao-a31b17331](https://www.linkedin.com/in/jason-poh-kok-hao-a31b17331) |
| 5 | **Tye Zi Li** | 231373@student.upm.edu.my | Mobile Integration / Testing Developer | [linkedin.com/in/zi-li-tye-9a68b7445](https://www.linkedin.com/in/zi-li-tye-9a68b7445) |
| 6 | **Lim Ye Xuan** | 230847@student.upm.edu.my | Business / Quality Coordinator | [linkedin.com/in/ye-xuan-lim-6a2ba6352](https://www.linkedin.com/in/ye-xuan-lim-6a2ba6352) |
