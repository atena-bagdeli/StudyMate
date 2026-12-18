# 📚 StudyMate

**An offline-first academic planner for students, built with Flutter.**
Courses, assignments, exams, a study timer, notes and voice recordings in one pastel-themed app. Everything is stored on your device, with no account and no internet required. The interface is fully bilingual (Persian / English) with RTL support and a Persian (Jalali) calendar.

> 🇮🇷 **StudyMate** یک اپلیکیشن آفلاین برای مدیریت امور تحصیلی است: درس‌ها، تکالیف، امتحانات، تایمر مطالعه، جزوه و یادداشت صوتی. بدون نیاز به ثبت‌نام یا اینترنت، با پشتیبانی کامل از فارسی، راست‌به‌چپ و تقویم شمسی.

## ✨ Features

- **Dashboard:** today's classes, upcoming deadlines, weekly overview chart, quick actions
- **Courses:** professor, location, per-day class times, color, class reminders, weekly schedule view
- **Course page:** every assignment, note, exam and recording of a course in one place
- **Assignments:** description, due date and time, priority, status, checklist, overdue tracking
- **Exams:** date, time and location per course, with countdown
- **Study timer:** start / pause / resume / stop, Pomodoro mode (25 + 5), session history
- **Notes:** auto-save, pinning, search, checklists, text formatting, mixed Persian/English text
- **Voice notes:** record, pause, play, rename, delete, grouped by course
- **Calendar:** monthly view with Jalali or Gregorian dates, showing classes, deadlines, exams and study sessions
- **Statistics:** study charts, task completion, per-course study time, GPA tracker
- **Semesters:** start a new term and archive the old one without losing any data
- **Settings:** light / dark mode, language, reminder switches, backup and restore
- **Bilingual:** Persian (RTL) and English (LTR), switchable at any time

## 🛠 Tech stack

| | |
|---|---|
| Framework | Flutter (Dart) |
| Storage | `shared_preferences` (local) |
| Dates | `shamsi_date` |
| Audio | `record`, `audioplayers` |
| HTTP | `http` (reading recorded audio on web) |
| Files | `path_provider` |

## 🚀 Run locally

```bash
git clone https://github.com/atena-bagdeli/StudyMate.git
cd StudyMate
flutter pub get
flutter run -d chrome
```

## 🗺 Roadmap

- [ ] Real push notifications (classes, deadlines, exams)
- [ ] Full rich-text editor (partial formatting, images, links)
- [ ] File attachments for assignments
- [ ] Weekly and daily calendar views
- [ ] Local database (Drift / SQLite)
- [ ] Android build and testing
- [ ] Speech-to-text for voice notes

## ⚠️ Known limitations

- Reminders appear only while the app is open.
- On the web, voice recordings live in browser storage, which is limited in size.
- Recordings are not included in the backup text.

---

Made with 💜 by [@atena-bagdeli](https://github.com/atena-bagdeli)
