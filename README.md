# Task Management (MicroJob Flutter App)

Flutter mobile app for the MicroJob Task Management platform. It uses the same Laravel REST API as the website.

Backend repository: https://github.com/Nazmul64/taskmanagement

## Features
- Login / Registration (196 countries, Bangladesh default, referral code)
- Subscription packages (multiple active packages, wallet purchase, payment proof upload)
- Daily tasks with 12-hour cooldown timer, screenshot evidence, timer & ad-click tasks
- Wallet: deposit, withdraw, statement
- Multi-level referral tree with profile pictures
- Client mode (post jobs), Leaderboard, Notifications
- Custom center toast notifications

## Setup
```bash
flutter pub get
# set your API base URL in lib/core/api_config.dart
flutter run
```
