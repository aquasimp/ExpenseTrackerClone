# Gist Money — Implementation Decisions & Release Notes

## Release 1 Decisions
1. **Logo Asset Processing (`logo.png`)**:
   - The source `logo.png` (2752×1536) contains the circular G-arrow emblem centered at `(1376, 768)` on a `#14151A` dark background with a small corner watermark in the bottom-right.
   - Cropped squarely around the emblem without redrawing or modifying the artwork, generated a premultiplied transparent foreground (`assets/images/ic_launcher_foreground.png` & mipmaps) scaled to fit the 66% Android Adaptive Icon safe zone over `#14151A` background (`@color/ic_launcher_background`), plus a matching `#14151A` splash screen drawable (`splash_logo.png`) and `assets/images/app_logo.png` for the About screen.
2. **Bundled Typography (`Outfit` & `Inter`)**:
   - Instantiated static `Regular (400)`, `Medium (500)`, `SemiBold (600)`, and `Bold (700)` TTF weights from official Google Fonts `Outfit` and `Inter` sources into `assets/fonts/` so no runtime font download occurs.
   - All numeric amounts use `FontFeature.tabularFigures()`.
3. **Color Tokens**:
   - Sampled directly from the 7 reference screenshots: scaffold `#121619`, card/nav surface `#1E2128`, Home donut surface `#1A1D22`, subtle borders `#2A2E37`, expense `#C75B5B`, income `#22C55E`, and exact category palette (`#A0583F`, `#A8661E`, `#2F86B5`, `#2F5A5A`, `#8B2E3C`, `#4C8A4F`, `#5B3F8F`).
4. **Deterministic UUID v5 Seeds**:
   - Built-in default account (`Cash`), default categories (`Food & Dining`, `Groceries`, `Shopping`, `Entertainment`, `Travel`, `Bills`, `Rent`, `Health`, `Education`, `Transport`, `Salary`, `Others`), and starter tags (`vacation`, `amazon`, `business`) use RFC 4122 UUID v5 IDs derived from stable keys (`gistmoney.*`) instead of random v4 IDs, preventing duplicate default rows when merging across devices during Release 3 cloud sync.
5. **Credit Card Balance Invariant**:
   - All accounts share the single integer-paise formula `balance = openingBalance + income - expense + transferIn - transferOut`.
   - For `credit_card` accounts, opening unpaid outstanding is stored as `-openingOutstanding`, so expenses reduce `balance` (increasing `outstanding = (-balance).clamp(0, ...)` and decreasing `availableCredit = creditLimit + balance`), while transfers into the credit card pay down the balance and restore `availableCredit`.
6. **Zero Paywall Adherence**:
   - Removed all "Go Premium" and "Unlock Premium Features" UI from the More screen and FAQs; placed `Lending & Borrowing` directly in the 6th grid tile slot on More.
7. **Package & Toolchain Adjustments**:
   - Updated calls for `flutter_riverpod 3.5.0`, `csv 8.0.0` (`csv.encode`/`csv.decode`), `file_picker 13.4.1` (`FilePicker.pickFile`), and `share_plus 13.3.1` (`SharePlus.instance.share(ShareParams(...))`), and migrated imports to `package:material_ui/material_ui.dart` for Flutter 3.50.1.
