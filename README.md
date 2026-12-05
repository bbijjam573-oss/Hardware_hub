# Hardware Hub

An offline-first shop manager for hardware inventory, checkout, suppliers, customers, and sales.

## Screens

- First-run shop setup and owner PIN login
- Shop profile setup with required shop name, owner, phone, address, and optional email, GSTIN, and logo
- Dashboard with sales, inventory value, and low-stock totals
- Product catalogue with add, edit, delete, search, and categories
- Multi-item checkout with stock checks and payment tracking
- Cash tender entry with automatic change-to-give calculation
- Branded A4 invoice with shop logo and contact details, plus print / save as PDF
- Purchase / stock receiving
- Sales and invoice history
- Customer and supplier lists
- Reports and settings

## Run

From this folder, use PowerShell:

```powershell
flutter pub get
flutter run -d chrome
```

To run the Windows desktop version instead, use `flutter run -d windows`.

## JSON data

Windows and mobile builds write `hardware_hub_database.json` in the app's support folder. Chrome keeps the same JSON data in browser storage; use **Settings → Download JSON backup** to save a `.json` file. Shop contact details and the selected logo are stored in the same JSON profile. Existing product and stock-history data from the earlier app is migrated when available.

The owner PIN is a local app lock. Data is stored on this device; there is no online account or cloud sync.
