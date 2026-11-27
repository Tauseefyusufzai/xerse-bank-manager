# Xerse Bank Manager

A privacy-first, offline Flutter application for Android that automatically tracks bank debits and credits from SMS alerts, organizes transactions across multiple bank accounts, and provides an in-app spreadsheet viewer with one-tap CSV export.

Developed by **Tauseef Yusufzai**.

---

## Features

- **Automatic SMS Detection & Inbox Scan**
  - Listens for incoming bank SMS in real time (foreground and background via `IncomingSmsReceiver`) and scans the latest 250 inbox messages on startup or manual refresh.
  - Parses debit/credit type, amount (`₹`, `Rs.`, `INR`, `Re.`), masked account numbers, bank name, merchant/payee, and transaction timestamp.
  - Tracks deleted SMS transactions locally so removed entries are never re-imported during subsequent scans, with instant **Undo** support.
- **Multi-Bank Recognition**
  - Automatically identifies **Axis Bank**, **ICICI Bank**, **HDFC Bank**, **Bank of Baroda**, **Punjab National Bank (PNB)**, **State Bank of India (SBI)**, **Kotak Bank**, **Canara Bank**, **Union Bank of India**, **IDFC FIRST Bank**, and **IndusInd Bank** (with fallback sender identification).
- **Dashboard & Visual Analytics**
  - Switch between **Daily**, **Monthly**, and **All Time** views with interactive charts (`fl_chart`) and focus modes for Net Cash Flow, Expenses, and Income.
- **Per-Bank Accounts View**
  - Inspect isolated debit totals, credit totals, net cash flow, and transaction history for each bank account.
- **Transactions, Manual Entry & Grouping**
  - Search by merchant, bank, account, amount, or label; filter by `Debit`/`Credit`, bank, and custom group/tag (presets such as `Marriage`, `Trip`, `Shopping`, `Dining`, `Medical`, `Home`, `Fuel`, `Groceries`, `Personal`, plus custom groups).
  - Add manual entries directly from the app bar or floating action button.
- **Built-In Spreadsheet Viewer & CSV Export**
  - View the full ledger in an in-app spreadsheet grid with search, bank/type filtering, and chronological sorting.
  - Export transactions with UTF-8 BOM encoding (`.csv`) and a financial summary footer via the native OS share sheet—ready for Microsoft Excel, Google Sheets, LibreOffice, and Apple Numbers.
- **100% On-Device & Private**
  - No cloud sync or Google Drive setup required; all parsed transactions, groups, and preferences are stored locally via `shared_preferences`.

---

## Tech Stack & Dependencies

- **Framework:** Flutter (Material 3, Dart SDK `^3.13.5`)
- **Packages:**
  - [`telephony`](https://pub.dev/packages/telephony) — Android SMS inbox scanning & background SMS listener
  - [`fl_chart`](https://pub.dev/packages/fl_chart) — Dashboard charts & visualizations
  - [`shared_preferences`](https://pub.dev/packages/shared_preferences) — Local on-device persistence
  - [`csv`](https://pub.dev/packages/csv) — RFC-compliant CSV spreadsheet generation
  - [`path_provider`](https://pub.dev/packages/path_provider) & [`share_plus`](https://pub.dev/packages/share_plus) — Temporary file creation & OS share sheet export
  - [`intl`](https://pub.dev/packages/intl) — Date, time, and currency formatting

---

## Project Structure

```text
lib/
├── main.dart                         # App entry point, navigation tabs & SMS listener
├── models/
│   └── transaction.dart              # ParsedTransaction model & bank branding helpers
├── screens/
│   ├── dashboard_screen.dart         # Daily/Monthly/All-Time overview & charts
│   ├── accounts_screen.dart          # Per-bank isolated ledger & summaries
│   ├── transactions_screen.dart      # Searchable/filterable transaction list & tags
│   ├── sheet_viewer_screen.dart      # In-app spreadsheet grid & CSV export
│   └── about_screen.dart             # App & developer information
├── services/
│   ├── sms_parser.dart               # Regex-based Indian bank SMS parser
│   ├── spreadsheet_service.dart      # UTF-8 BOM CSV builder & share helper
│   └── storage_service.dart          # Local storage, deduplication & group presets
└── widgets/
    ├── add_transaction_modal.dart    # Manual transaction entry modal
    └── group_modal.dart              # Custom transaction group/tag picker
test/                                 # Unit & widget tests (SMS parser, CSV, UI)
```

---

## Getting Started

### Prerequisites

- [Flutter SDK](https://docs.flutter.dev/get-started/install) compatible with Dart `^3.13.5`
- Android SDK / physical Android device or emulator (required for SMS permissions and `telephony` features)

### Installation & Run

1. **Clone the repository:**
   ```bash
   git clone https://github.com/Tauseefyusufzai/xerse-bank-manager.git
   cd xerse-bank-manager
   ```

2. **Install dependencies:**
   ```bash
   flutter pub get
   ```

3. **Run on a connected Android device:**
   ```bash
   flutter run
   ```

4. **Run tests:**
   ```bash
   flutter test
   ```

---

## Android Permissions

To read existing transaction alerts and listen for new bank SMS in the background, the Android manifest declares:

- `READ_SMS` & `RECEIVE_SMS` — Parse bank transaction alerts locally on-device
- `WAKE_LOCK` & `FOREGROUND_SERVICE` — Support background SMS handling
- `POST_NOTIFICATIONS` — Notification support on Android 13+

---

## License

This project is licensed under the terms of the [LICENSE](LICENSE) file in this repository.
