# 📊 Custom Sales Order ALV Report

> **ZSO_ALV_REPORT** — A production-grade SAP ABAP custom report for the Sales & Distribution module, delivering a consolidated, interactive view of Sales Order data with real-time status indicators and drill-down navigation.

[![SAP](https://img.shields.io/badge/SAP-ABAP-blue?logo=sap)](https://www.sap.com)
[![Module](https://img.shields.io/badge/Module-SD%20%7C%20Sales%20%26%20Distribution-orange)](https://www.sap.com)
[![ALV](https://img.shields.io/badge/ALV-REUSE__ALV__GRID__DISPLAY-green)](https://www.sap.com)
[![License](https://img.shields.io/badge/License-MIT-yellow)](LICENSE)

---

## 📋 Overview

Standard SAP reports like **VA05** provide limited, pre-configured output that cannot accommodate organisation-specific layouts or multi-table consolidated views. This project addresses those gaps by delivering a single custom report that combines:

- Sales Order **header** data (VBAK)
- **Item-level** details (VBAP)
- **Customer** information (KNA1)
- Real-time **processing status** (VBUK)

The report is built with a modular ABAP architecture, optimised for performance, and supports interactive grid features including traffic light indicators, subtotals, layout variants, and single-click drill-down into VA03.

---

## ✨ Features

| Feature | Description |
|---|---|
| 🎛️ **Selection Screen** | Filter by Sales Org, Customer, Date Range, Document Type, and Status |
| 📅 **Default Date Range** | Automatically pre-fills the last 90 days on initialisation |
| 🚦 **Traffic Light Indicators** | Green = Open/Complete · Yellow = In Process · Red = Blocked |
| 📊 **Interactive ALV Grid** | Sort, filter, column resize, and freeze — all out of the box |
| ➕ **Subtotals** | Net Value subtotals grouped by Sales Organisation and Customer |
| 💰 **Grand Total** | Cumulative Net Value displayed at the foot of the report |
| 🖱️ **Drill-Down Navigation** | Hotspot click on any Sales Order opens VA03 directly |
| 💾 **Layout Variants** | Save and reload personalised column layouts |
| 📄 **Top-of-Page Header** | Displays report title, executing user, run time, and record count |

---

## 🛠️ Technology Stack

```
Language        : ABAP (Advanced Business Application Programming)
SAP Module      : SD — Sales & Distribution
ALV Engine      : REUSE_ALV_GRID_DISPLAY (Function Group: SLVC_FULLSCREEN)
Callbacks       : TOP_OF_PAGE · USER_COMMAND
Data Access     : INNER JOIN · FOR ALL ENTRIES · BINARY SEARCH
Performance     : FIELD-SYMBOLS · SORT-based lookups
Variant Mgmt    : REUSE_ALV_VARIANT_F4
Navigation      : SET PARAMETER ID · CALL TRANSACTION VA03
```

---

## 🗄️ SAP Tables Used

| Table | Description | Role in Report |
|---|---|---|
| `VBAK` | Sales Document Header | Order number, date, type, org, currency |
| `VBAP` | Sales Document Item | Material, quantity, price, net value |
| `KNA1` | Customer Master (General) | Customer name enrichment |
| `VBUK` | Sales Document Status Header | Overall, delivery, and billing status |

---

## 🔄 Program Flow

```
START-OF-SELECTION
        │
        ▼
  FETCH_DATA
  ├─ SELECT VBAK ⟶ INNER JOIN KNA1    (Header + Customer Name)
  ├─ SELECT VBAP FOR ALL ENTRIES       (Item Details)
  └─ SELECT VBUK FOR ALL ENTRIES       (Status Information)
        │
        ▼
  PROCESS_DATA
  └─ Loop VBAP → BINARY SEARCH VBAK/VBUK → Assign Traffic Light
        │
        ▼
  DISPLAY_ALV
  ├─ BUILD_FIELDCAT   → Column definitions (via DEFINE macro)
  ├─ BUILD_LAYOUT     → Traffic light, zebra, grand total
  ├─ BUILD_SORT       → Subtotals by VKORG → KUNNR → VBELN
  └─ REUSE_ALV_GRID_DISPLAY
        ├─ TOP_OF_PAGE  (Callback) → Report header rendering
        └─ USER_COMMAND (Callback) → Hotspot → SET PARAMETER → VA03
```

---

## 🚀 Installation & Execution

### Option A — SAP GUI (SE38)

```
1. Log in to your SAP system and open transaction SE38.
2. Enter program name:  ZSO_ALV_REPORT
3. Click Create → set Type as "Executable Program".
4. Paste the complete source code from ZSO_ALV_REPORT.abap.
5. Activate the program (Ctrl + F3).
6. Execute (F8) — the selection screen will appear.
```

### Option B — Eclipse ADT (ABAP Development Tools)

```
1. Open Eclipse with the ABAP Development Tools plugin installed.
2. Connect to your SAP system via New ABAP Project.
3. Navigate to:  Project → Source Library → $TMP (or your package)
4. Right-click → New → ABAP Program → Enter ZSO_ALV_REPORT.
5. Paste source code, then Activate (Ctrl + F3).
6. Run via  Run → Run As → ABAP Application (F8).
```

### Prerequisites

- SAP ECC 6.0 or S/4HANA (any release)
- Developer access with `S_DEVELOP` authorization
- SD module active with VBAK / VBAP / VBUK / KNA1 data
- Message class `ZSD` (or swap to any active message class)

---

## 🧱 Code Structure

```
ZSO_ALV_REPORT.abap
│
├── TYPE POOLS          slis                          (ALV global types)
├── CONSTANTS           gc_program, gc_light_*, etc.
├── TYPE DEFINITION     ty_output                     (combined output structure)
├── INTERNAL TABLES     gt_output, gt_vbak, gt_vbap, gt_kna1, gt_vbuk
├── FIELD-SYMBOLS       <fs_output>, <fs_vbak>, <fs_vbap>, <fs_vbuk>
│
├── SELECTION-SCREEN
│   ├── BLOCK b1        s_vkorg, s_kunnr, s_erdat, s_auart, s_gbsta
│   └── BLOCK b2        p_maxrec, p_vari
│
├── INITIALIZATION      → FORM initialization
├── AT SELECTION-SCREEN → FORM f4_variant
├── START-OF-SELECTION  → FORM fetch_data → process_data → display_alv
│
└── FORM ROUTINES
    ├── initialization    Default date range (last 90 days)
    ├── f4_variant        F4 help for layout variant
    ├── fetch_data        JOIN + FOR ALL ENTRIES selects
    ├── process_data      Table merge + traffic light assignment
    ├── display_alv       REUSE_ALV_GRID_DISPLAY call
    ├── build_fieldcat    DEFINE macro-based column catalog
    ├── build_layout      INFO_FIELDNAME, zebra, grand total
    ├── build_sort        Subtotal breaks on VKORG and KUNNR
    ├── top_of_page       ALV header callback (COMMENTARY_WRITE)
    └── user_command      Hotspot/double-click → VA03 navigation
```

---

## 🔮 Future Enhancements

- [ ] Add **CDS View** / OData layer for Fiori-based access
- [ ] Integrate **PDF export** via ABAP2PDF or SAPscript
- [ ] Add **email dispatch** of ALV output via `SO_NEW_DOCUMENT_ATT_SEND_API1`
- [ ] Extend status mapping to support **custom GBSTA values** via configurable table
- [ ] Add **ALV toolbar buttons** for batch processing actions (mass block / release)
- [ ] Migrate to **CL_GUI_ALV_GRID** (OO ALV) for richer event handling
- [ ] Add **change document** drill-down (CDHDR / CDPOS) per order line

---

## 👤 Author

| Field | Details |
|---|---|
| **Name** | Anubhaba Swain |
| **Roll Number** | 2306105 |
| **University** | KIIT University |
| **Programme** | SAP ABAP Developer Certification Track — C_ABAPD |
| **Batch** | 2027 |
| **Submission Date** | April 21, 2026 |

---

## 📁 Repository Structure

```
📦 zso-alv-report
 ┣ 📄 ZSO_ALV_REPORT.abap     ← Main ABAP source code
 ┣ 📄 README.md                ← This file
 ┣ 📄 LICENSE                  ← MIT License
```

---

## 📄 License

```
MIT License

Copyright (c) 2026 Anubhaba Swain

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in
all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND.
```

---

> 💡 **Tip:** Clone this repository, paste the `.abap` file into SE38 or Eclipse ADT, activate, and execute. No transports or custom objects beyond the program itself are required for a sandbox environment.

```
⭐ If this project helped you, consider starring the repository!
```
