# Zippto Night Owl — Round 2 Build (Data Analyst · Gen AI)

**Author:** Shivani  
**Dataset:** `zippto_night_owl_v1.1` (340,249 raw order rows · 16 weeks · 4 cities · 28 stores · 42,000 customers)  
**Night Window:** `00:00–04:00 IST` · **Since Launch:** `≥ 28 September 2026, 00:00 IST` (8 weeks)

---

## Executive Verdict (CFO Summary)

> **Do not keep Night Owl or blanket free night delivery as-is.**  
> Late-night orders lose **₹190.53 per order** (total loss: **₹1,670,716** since launch) after fixed store-night costs, compared with **+₹97.09 per day order**. While waiving delivery fees lifted night orders per user by **+13.81% overall** (`p = 4.21e-6`), weekly lift collapsed from **+44.66% in Week 1 to −11.23% in Week 8**—a classic **novelty effect**, not a durable habit.  
> **Recommendation:** Pause universal 00:00–04:00 IST operations, sunset the blanket fee waiver, and pilot targeted night delivery in **Bengaluru & Mumbai only** with a minimum basket threshold and dynamic fee.

---

## Repository Contents

| File | Description |
|---|---|
| `index.html` | Interactive live executive dashboard (M1–M7, 12 questions, experiment novelty decay, printable CFO memo, Bonus chat). Ready for GitHub Pages. |
| `zippto_analysis.py` | Reproducible Python ETL, M1 cleaning audit, M2 unit economics, and M4 experiment readout. |
| `zippto_queries.sql` | All 12 business questions in PostgreSQL / DuckDB SQL. |
| `zippto_summary_charts.png` | Summary chart panel (Night CM/order by city, Net GMV since launch, Weekly free-delivery lift). |
| `zippto_night_owl_report.pdf` | Exported 1-page executive report & CFO memo. |

---

## M1 · Data Quality & Cleaning Summary

- **Raw order rows:** `340,249`
- **UTC-stamped raw rows (`source_system = 'legacy_pos'`):** `102,224` → shifted `+05:30` to `Asia/Kolkata` (IST)
- **Duplicate `order_id` rows removed:** `3,702` (preferring `app` over `legacy_pos` when dual-logged)
- **City spelling variants normalized:** `bengaluru/bangalore/blr → Bengaluru`, `mumbai/bombay → Mumbai`, `gurugram/gurgaon → Gurugram`, `hyderabad/hyd → Hyderabad`
- **Test orders removed (`is_test = TRUE`):** `900`
- **Delivered orders kept (all 16 weeks):** `316,981` (`REFUNDED` negative rows linked separately by `order_id`)

---

## M3 · The 12 Business Questions (Verified Answers)

| # | Question | Verified Answer |
|---:|---|---|
| 1 | Delivered orders after cleaning (all 16 weeks) | **316,981** |
| 2 | Net GMV (GMV minus refunds) by city since launch, ranked | **1. Bengaluru:** ₹9,545,340.44 · **2. Mumbai:** ₹8,664,450.23 · **3. Hyderabad:** ₹5,131,234.25 · **4. Gurugram:** ₹5,057,120.03 |
| 3 | Share of orders since launch that are night orders (%) | **16.91%** *(8,769 / 51,866)* |
| 4 | AOV (GMV) — Night vs. Day since launch | **Night:** ₹474.36 · **Day:** ₹575.10 |
| 5 | On-time % — Night vs. Day since launch | **Night:** 79.67% · **Day:** 67.00% |
| 6 | Contribution margin / order *(incl. zero-order store-nights)* | **Night:** **₹−190.53** *(Total: ₹−1,670,716)* · **Day:** **₹+97.09** |
| 7 | City with most negative night CM / order | **Hyderabad** *(₹−287.36)* — Gurugram ₹−283.59 · Mumbai ₹−145.51 · Bengaluru ₹−130.24 |
| 8 | Night repeat rate (≥ 2 night orders since launch) | **39.27%** *(2,237 / 5,697)* |
| 9 | Refund rate (refunded GMV as % of GMV) | **Night:** 3.63% · **Day:** 1.59% |
| 10 | Duplicate order rows removed | **3,702** |
| 11 | Raw rows with timestamps stamped in UTC | **102,224** |
| 12 | Experiment: night orders/user & % lift | **Free delivery:** 0.2222 *(n=21,098)* · **Control:** 0.1952 *(n=20,902)* · **Lift: +13.81%** *(95% CI: +0.0155 to +0.0384, p = 4.21e-6)* |

---

## How to Run Locally

```bash
pip install pandas numpy scipy
python zippto_analysis.py
```

To view the live dashboard, open `index.html` in any browser or enable **GitHub Pages** (`Settings → Pages → Deploy from main branch / root`).