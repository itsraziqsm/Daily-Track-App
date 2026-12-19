<div align="center">

<img src="assets/branding/logo.png" alt="GroU logo" width="96">

# GroU

**A personal discipline tracker for your daily routine.**<br>
GroU follows a 24-hour schedule, marks each task on time, late or cancelled, and keeps your agenda, goals and money in the same app. It is for anyone who wants to build discipline around a fixed daily routine.

![Flutter](https://img.shields.io/badge/Flutter-3.41-02569B?logo=flutter&logoColor=white)
![Dart](https://img.shields.io/badge/Dart-3-0175C2?logo=dart&logoColor=white)
![Android](https://img.shields.io/badge/Android-app-3DDC84?logo=android&logoColor=white)
![SQLite](https://img.shields.io/badge/sqflite-local%20storage-003B57?logo=sqlite&logoColor=white)
![Provider](https://img.shields.io/badge/state-Provider-7E57C2)
![Version](https://img.shields.io/badge/version-1.4.0-F0871F)

<img src="docs/img/hero.png" alt="GroU screens: Today (Sol), Installments (Abyssus), Target history chart (Imperium) and Agenda (Gründorf)" width="100%">

</div>

> The app's interface is in **Indonesian**. All data stays on the device. There is no account and no backend.

## ✨ Features

### 📅 Daily routine
- **Today timeline**: a vertical timeline built from the template assigned to each weekday (24-hour format).
- **Automatic status**: tasks are *on time*, *late* (past a tolerance you choose) or *cancelled* with a reason. Each status has its own animation.
- **Hold a task**: long-press to cancel it with a reason, or set a reminder *n* minutes before it starts. The reminder can repeat on chosen weekdays and is added to the Agenda.
- **Templates**: edit the routine and decide which template runs on which day.
- **Days off & exceptions**: mark a date or a range as a day off (sick, leave, going home for the holidays) or give it a different template. Days off don't count: streaks don't break and stats don't drop.

### 🗓️ Agenda
- **Monthly calendar**: events outside the routine, such as meetings, exams or the gym.
- **Repeats and reminders**: repeating events and per-event reminders.
- **Linked agenda items**: items created from a task follow that task's time and title automatically.

### 🎯 Targets
- **Four kinds**: streaks (counted from your logs), values (e.g. weight 80 → 72 kg), counts per week, month or year, and savings goals.
- **Progress cards**: each card fills with color as you progress. Status shows *on track*, *behind* or *missed deadline*.
- **History chart**: thin gradient bars rise to a smooth curve (older weeks are averaged). Each bar is colored by how close it is to the target, from the theme's warning color through yellow to its success color. Drag along it to read the values.

### 💰 Finance
- **Monthly budget**: salary, a projection of this month's balance, and the transaction history.
- **Fixed costs & installments**: tap the wallet card to manage them on their own page, with a sliding switch between the two.
- **Installments**:
  - *bound*: a fixed amount every month for a set tenor, with "3/12 months · Rp2.7M left";
  - *unbound*: a debt you pay off any time, in any amount.
- **Due dates**: give a fixed cost or installment a monthly due day, tick it as *paid this month* (with optional proof), and get reminders two days before and on the day. Overdue and upcoming bills show on the Finance tab.
- **Attach proof** (optional toggle) when logging an expense, paying a debt, or for this month's bound installment: take a photo with the phone's camera app or pick one from the gallery. Images are always shrunk (max 1600 px, JPEG) and stripped of EXIF/GPS before they are saved privately in the app.
- **My Wallet**: savings balance and its yearly projection, the active month's report, and per-category averages. Pull the wallet card down to open it.

### 🎨 Themes
- **Built-in themes**: **Sol** (light cream) and **Luna** (warm dark), or *follow device*, which switches between them.
- **Signature themes**: **Soren** (Raja Ampat sea and sand), **Parvata** (misty mountain blue), **Imperium** (Roman terracotta on marble), **Abyssus** (deep-sea teal, dark) and **Gründorf** (green meadow under a light-blue sky).
- **Full-screen picker**: swipe through the themes and the whole screen recolors live; nothing changes until you tap *Pakai*.

### 🧭 Navigation
- **Framed layout**: the app sits in a rounded panel inside a frame in the theme's ink color; the four tabs are icon-only in the bottom frame, and the active tab's pill slides along as you swipe between pages.

### 🔒 Privacy, notifications & insights
- **App lock**: lock the whole app or only chosen sections, with a 6-digit PIN or a pattern, plus optional biometrics. The code is stored as a salted PBKDF2 hash.
- **Scheduled notifications**: task reminders, morning and evening summaries, agenda reminders, bill due-date reminders and a spending alert.
- **Home-screen widgets (Android)**: *Today* shows the current or next task with today's progress (e.g. 3/23); *Log expense* opens the expense form in one tap, behind the app lock if one is set.
- **Ringtones**: choose a custom ringtone and manage a ringtone library.
- **Statistics**: a weekly discipline ring and the most common cancellation reasons.

## 📸 Screenshots

All screenshots use sample data generated by the test suite.

<details>
<summary><b>📅 Today</b></summary>
<br>

| Timeline | Scrolled header | Hold a task | Reminder | Cancel with reason |
|:-:|:-:|:-:|:-:|:-:|
| <img src="docs/img/today.png" width="180"> | <img src="docs/img/today-scrolled.png" width="180"> | <img src="docs/img/today-hold.png" width="180"> | <img src="docs/img/today-remind.png" width="180"> | <img src="docs/img/today-cancel.png" width="180"> |

</details>

<details>
<summary><b>🗓️ Agenda</b></summary>
<br>

| Calendar | New agenda item |
|:-:|:-:|
| <img src="docs/img/agenda.png" width="180"> | <img src="docs/img/agenda-sheet.png" width="180"> |

</details>

<details>
<summary><b>🎯 Targets</b></summary>
<br>

| Target list | Value target | Reading the chart | Streak | Savings goal |
|:-:|:-:|:-:|:-:|:-:|
| <img src="docs/img/targets.png" width="180"> | <img src="docs/img/target-value.png" width="180"> | <img src="docs/img/target-chart-seek.png" width="180"> | <img src="docs/img/target-streak.png" width="180"> | <img src="docs/img/target-finance.png" width="180"> |

</details>

<details>
<summary><b>💰 Finance</b></summary>
<br>

| Monthly budget | Attach proof | Fixed costs | Installments | New installment | My Wallet | Monthly report |
|:-:|:-:|:-:|:-:|:-:|:-:|:-:|
| <img src="docs/img/finance.png" width="180"> | <img src="docs/img/finance-proof.png" width="180"> | <img src="docs/img/finance-fixed.png" width="180"> | <img src="docs/img/finance-installments.png" width="180"> | <img src="docs/img/finance-installment-sheet.png" width="180"> | <img src="docs/img/wallet.png" width="180"> | <img src="docs/img/wallet-report.png" width="180"> |

</details>

<details>
<summary><b>🎨 Themes</b></summary>
<br>

| Theme picker | Swipe to preview |
|:-:|:-:|
| <img src="docs/img/theme-picker.png" width="180"> | <img src="docs/img/theme-picker-swipe.png" width="180"> |

| Luna | Soren | Parvata | Imperium | Abyssus | Gründorf |
|:-:|:-:|:-:|:-:|:-:|:-:|
| <img src="docs/img/theme-luna.png" width="150"> | <img src="docs/img/theme-soren.png" width="150"> | <img src="docs/img/theme-parvata.png" width="150"> | <img src="docs/img/theme-imperium.png" width="150"> | <img src="docs/img/theme-abyssus.png" width="150"> | <img src="docs/img/theme-grundorf.png" width="150"> |

</details>

<details>
<summary><b>🔒 Settings, security & notifications</b></summary>
<br>

| Settings | App lock | PIN screen | Notifications | Ringtone |
|:-:|:-:|:-:|:-:|:-:|
| <img src="docs/img/settings.png" width="180"> | <img src="docs/img/app-lock.png" width="180"> | <img src="docs/img/lock-pin.png" width="180"> | <img src="docs/img/notifications.png" width="180"> | <img src="docs/img/ringtone.png" width="180"> |

| Statistics | Cancellation log | Templates |
|:-:|:-:|:-:|
| <img src="docs/img/stats.png" width="180"> | <img src="docs/img/cancel-log.png" width="180"> | <img src="docs/img/templates.png" width="180"> |

</details>

## 🚀 Getting started

The repo holds the Dart/Flutter sources only. Generate the Android project once, then run:

```bash
flutter create --platforms=android .   # generates android/ around the existing lib/
flutter pub get
flutter run
```

Run the tests:

```bash
flutter test                                                   # all screens, every theme
flutter test --update-goldens --dart-define=SCREENSHOTS=true   # + screenshots to test/screenshots/
```

## 📚 Documentation

| Document | Contents |
|---|---|
| [docs/FEATURES.md](docs/FEATURES.md) | Detailed behaviour of every feature (Indonesian) |
| [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) | Code structure, running and testing (Indonesian) |
| [docs/THEME_JSON.md](docs/THEME_JSON.md) | How to write a theme palette as JSON (Indonesian) |
| [ANDROID_SETUP.md](ANDROID_SETUP.md) | Android setup: app name, icons, biometrics, notifications |

## 🗺️ Roadmap

- **Real progress report (PDF)**: when a value target is reached, view and export every recorded entry by date, not just the weekly curve.
- **Multi-language support**: move the ~380 hard-coded Indonesian strings to `gen-l10n` (`.arb` files), read the date/number locale from the chosen language instead of a fixed `id_ID`, and translate notifications and model labels. English first.
