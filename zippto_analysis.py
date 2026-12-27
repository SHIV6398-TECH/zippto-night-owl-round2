"""
Zippto Night Owl — Round 2 Data Analyst (Gen AI) Build
Author: Shivani
Reproducible end-to-end ETL, M1-M4 analysis, and Bonus checks.
"""
import json
import numpy as np
import pandas as pd
from scipy import stats

def run_pipeline(data_dir="."):
    with open(f"{data_dir}/cost_sheet.json") as f:
        cost_sheet = json.load(f)
    rider_cost_df = pd.read_csv(f"{data_dir}/cost_rider_by_hour.csv")
    stores = pd.read_csv(f"{data_dir}/stores.csv")
    customers = pd.read_csv(f"{data_dir}/customers.csv")
    exp = pd.read_csv(f"{data_dir}/experiment_assignment.csv")
    orders = pd.read_csv(f"{data_dir}/orders.csv", low_memory=False)

    # M1: Data Quality & Cleaning
    raw_rows = len(orders)
    utc_raw_rows = int((orders["source_system"] == "legacy_pos").sum())

    city_map = {
        "bengaluru": "Bengaluru", "bangalore": "Bengaluru", "blr": "Bengaluru",
        "mumbai": "Mumbai", "bombay": "Mumbai",
        "gurugram": "Gurugram", "gurgaon": "Gurugram",
        "hyderabad": "Hyderabad", "hyd": "Hyderabad"
    }
    orders["city_clean"] = orders["city"].str.strip().str.lower().map(city_map)

    # Convert mixed UTC / IST timestamps to Asia/Kolkata (IST)
    orders["ts_ist"] = pd.to_datetime(orders["created_at"], utc=True, errors="coerce").dt.tz_convert("Asia/Kolkata")
    orders["hour_ist"] = orders["ts_ist"].dt.hour
    orders["is_night"] = (orders["hour_ist"] >= 0) & (orders["hour_ist"] < 4)
    launch_ts = pd.Timestamp("2026-09-28 00:00:00", tz="Asia/Kolkata")
    orders["since_launch"] = orders["ts_ist"] >= launch_ts

    # Deduplicate by order_id (prefer app over legacy_pos)
    orders["source_rank"] = (orders["source_system"] == "app").astype(int)
    orders_sorted = orders.sort_values(["order_id", "source_rank"], ascending=[True, False])
    duplicates_removed = int(orders_sorted.duplicated(subset=["order_id"]).sum())
    dedup = orders_sorted.drop_duplicates(subset=["order_id"], keep="first").copy()

    # Remove test orders
    test_removed = int(dedup["is_test"].sum())
    non_test = dedup[~dedup["is_test"]].copy()

    delivered = non_test[non_test["status"] == "DELIVERED"].copy()
    refunds = non_test[non_test["status"] == "REFUNDED"].copy()

    # M2: Unit Economics
    rider_map = rider_cost_df.set_index("hour")["rider_cost_per_order"].to_dict()
    delivered["rider_cost"] = delivered["hour_ist"].map(rider_map)
    gm = cost_sheet["gross_margin_on_goods"]
    pkg = cost_sheet["packaging_cost_per_order"]
    store_night_cost = cost_sheet["night_store_cost_per_store_per_night_inr"]

    delivered["net_revenue"] = gm * (delivered["gmv"] - delivered["discount"]) + delivered["delivery_fee"]
    delivered["cm_pre_store"] = delivered["net_revenue"] - delivered["rider_cost"] - pkg

    del_launch = delivered[delivered["since_launch"]].copy()
    ref_launch = refunds[refunds["since_launch"]].copy()

    night_stores = stores[stores["night_enabled"]].copy()
    max_date = orders["ts_ist"].dropna().max().date()
    n_nights = len(pd.date_range("2026-09-28", max_date, freq="D"))
    total_night_store_cost = len(night_stores) * n_nights * store_night_cost

    night_del = del_launch[del_launch["is_night"]]
    day_del = del_launch[~del_launch["is_night"]]

    results = {
        "Q1_delivered_orders_16w": len(delivered),
        "Q2_net_gmv_by_city": (del_launch.groupby("city_clean")["gmv"].sum()
                               .add(ref_launch.groupby("city_clean")["gmv"].sum(), fill_value=0)
                               .sort_values(ascending=False).round(2).to_dict()),
        "Q3_night_share_pct": round(100.0 * del_launch["is_night"].mean(), 2),
        "Q4_aov_night": round(night_del["gmv"].mean(), 2),
        "Q4_aov_day": round(day_del["gmv"].mean(), 2),
        "Q5_ontime_night_pct": round(100.0 * (night_del["delivered_minutes"] <= night_del["promised_minutes"]).mean(), 2),
        "Q5_ontime_day_pct": round(100.0 * (day_del["delivered_minutes"] <= day_del["promised_minutes"]).mean(), 2),
        "Q6_cm_night": round((night_del["cm_pre_store"].sum() - total_night_store_cost) / len(night_del), 2),
        "Q6_cm_day": round(day_del["cm_pre_store"].mean(), 2),
        "Q8_night_repeat_pct": round(100.0 * (night_del.groupby("customer_id").size() >= 2).mean(), 2),
        "Q9_refund_rate_night_pct": round(100.0 * (-ref_launch[ref_launch["is_night"]]["gmv"].sum()) / night_del["gmv"].sum(), 2),
        "Q9_refund_rate_day_pct": round(100.0 * (-ref_launch[~ref_launch["is_night"]]["gmv"].sum()) / day_del["gmv"].sum(), 2),
        "Q10_duplicates_removed": duplicates_removed,
        "Q11_raw_utc_rows": utc_raw_rows,
    }
    return results

if __name__ == "__main__":
    print(json.dumps(run_pipeline(), indent=2))
