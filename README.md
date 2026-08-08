# E-Commerce Sales & Profitability Analytics (SQL)

End-to-end D2C analytics project: **synthetic commerce data → MySQL schema → 15 business SQL analyses → Power BI-ready model notes**.

Built for a denim apparel brand use-case (Retro Thread style): ~5,200 customers, multi-thousand orders across 18 months, plus marketing spend by channel.

> Dataset is **synthetic and reproducible** (`seed=42`) for portfolio use. Methods mirror real D2C reporting (revenue, margin, retention, ROAS/TACOS, CAC, LTV).

## Business questions answered
- How are revenue, AOV, and gross margin trending month over month?
- Which categories/products drive profit (not just revenue)?
- What is repeat-purchase rate, cohort retention, and time to second order?
- Which acquisition channels deliver better LTV:CAC?
- Is blended ROAS / TACOS healthy? (TACOS > 15% = watch-out)
- Where are returns concentrated (COD vs prepaid, category)?

## Stack
- **Python (Pandas/NumPy)** — reproducible data generator
- **MySQL 8.0+** — schema + analysis SQL (`LAG`, `LEAD`, `RANK`, `NTILE`, `CUME_DIST`, CTEs)
- **Power BI (optional)** — star-schema + DAX measure specs in `powerbi/dax_measures.txt`

## Repo structure
```text
ecommerce-sales-analytics/
├── data/
│   ├── generate_data.py
│   └── *.csv                    # generated sample data
├── sql/
│   ├── 01_schema.sql
│   └── 02_analysis_queries.sql  # 15 analysis queries
├── powerbi/
│   └── dax_measures.txt         # model + DAX specs (no .pbix required)
├── requirements.txt
└── README.md
```

## How to reproduce
```powershell
pip install -r requirements.txt
python data/generate_data.py
```

1. Run `sql/01_schema.sql` in MySQL  
2. Import the CSVs from `data/` (Workbench Table Data Import or `LOAD DATA`)  
3. Run queries in `sql/02_analysis_queries.sql`  
4. Optional: connect Power BI to MySQL/CSVs and implement measures from `powerbi/dax_measures.txt`

## Key findings (this synthetic dataset)
- Revenue is concentrated: top customers drive a large share of sales (Pareto / Q13)
- COD shows meaningfully higher return rates than prepaid → prepaid incentive test
- Average gap to 2nd order is multi-week → retention campaign window before drop-off
- Paid channels drive volume; organic/referral quality should be compared on LTV:CAC, not orders alone

## Skills demonstrated
SQL window functions · cohort analysis · RFM segmentation · ecommerce KPIs (ROAS/TACOS/CAC/LTV) · star-schema thinking · insight writing for business stakeholders

## Author
Sarthak Srivastava — Data / Business Analytics portfolio project
