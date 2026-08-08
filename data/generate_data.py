"""Generate a reproducible synthetic D2C commerce dataset (seed=42).

Outputs CSVs matching sql/01_schema.sql:
  customers.csv, products.csv, orders.csv, order_items.csv, marketing_spend.csv
"""
from __future__ import annotations

from pathlib import Path

import numpy as np
import pandas as pd

SEED = 42
OUT = Path(__file__).resolve().parent
rng = np.random.default_rng(SEED)

N_CUSTOMERS = 5200
N_PRODUCTS = 48
START = pd.Timestamp("2024-01-01")
END = pd.Timestamp("2025-06-30")

CHANNELS = ["Meta Ads", "Google", "Organic", "Referral"]
CHANNEL_P = [0.42, 0.23, 0.25, 0.10]
STATES = [
    ("Mumbai", "Maharashtra"),
    ("Pune", "Maharashtra"),
    ("Bengaluru", "Karnataka"),
    ("Delhi", "Delhi"),
    ("Jaipur", "Rajasthan"),
    ("Hyderabad", "Telangana"),
    ("Chennai", "Tamil Nadu"),
    ("Ahmedabad", "Gujarat"),
    ("Kolkata", "West Bengal"),
    ("Lucknow", "Uttar Pradesh"),
]
CATEGORIES = {
    "Jeans": ["Slim Fit Jeans", "Relaxed Jeans", "Cargo Denim", "Bootcut Jeans"],
    "Jackets": ["Trucker Jacket", "Sherpa Jacket", "Denim Shirt Jacket"],
    "Shirts": ["Oxford Shirt", "Overshirt", "Work Shirt"],
    "Accessories": ["Belt", "Cap", "Socks Pack"],
}


def main() -> None:
    # Products
    products = []
    pid = 1
    for cat, names in CATEGORIES.items():
        for name in names:
            for wash in ["Indigo", "Black", "Light"]:
                cost = float(rng.uniform(450, 1100))
                price = round(cost * float(rng.uniform(1.8, 2.6)), 2)
                products.append([pid, f"{name} - {wash}", cat, round(cost, 2), price])
                pid += 1
                if len(products) >= N_PRODUCTS:
                    break
            if len(products) >= N_PRODUCTS:
                break
        if len(products) >= N_PRODUCTS:
            break
    products_df = pd.DataFrame(
        products, columns=["product_id", "product_name", "category", "unit_cost", "list_price"]
    )

    # Customers
    cust_rows = []
    for cid in range(1, N_CUSTOMERS + 1):
        city, state = STATES[int(rng.integers(0, len(STATES)))]
        channel = rng.choice(CHANNELS, p=CHANNEL_P)
        first_dt = START + pd.Timedelta(days=int(rng.integers(0, (END - START).days - 30)))
        cust_rows.append([cid, first_dt.date(), city, state, channel])
    customers_df = pd.DataFrame(
        cust_rows, columns=["customer_id", "first_order_dt", "city", "state", "acq_channel"]
    )

    # Orders + items
    order_rows = []
    item_rows = []
    oid = 1
    for _, c in customers_df.iterrows():
        n_orders = int(rng.choice([1, 1, 1, 2, 2, 3, 4], p=[0.45, 0.15, 0.10, 0.15, 0.08, 0.05, 0.02]))
        order_dt = pd.Timestamp(c["first_order_dt"]) + pd.Timedelta(hours=int(rng.integers(10, 21)))
        for n in range(n_orders):
            if n > 0:
                order_dt = order_dt + pd.Timedelta(days=int(rng.integers(25, 120)))
            if order_dt > END:
                break
            pay = rng.choice(["prepaid", "COD"], p=[0.62, 0.38])
            # COD returns more often
            status = rng.choice(
                ["delivered", "returned", "cancelled"],
                p=[0.82, 0.12, 0.06] if pay == "prepaid" else [0.72, 0.22, 0.06],
            )
            order_rows.append([oid, int(c["customer_id"]), order_dt, status, pay])

            n_items = int(rng.integers(1, 4))
            chosen = products_df.sample(n=n_items, random_state=int(rng.integers(0, 1_000_000)))
            for _, p in chosen.iterrows():
                qty = int(rng.integers(1, 3))
                discount = float(rng.choice([0, 0, 0.05, 0.10, 0.15]))
                unit_price = round(float(p["list_price"]) * (1 - discount), 2)
                item_rows.append([oid, int(p["product_id"]), qty, unit_price])
            oid += 1

    orders_df = pd.DataFrame(
        order_rows, columns=["order_id", "customer_id", "order_dt", "order_status", "payment_method"]
    )
    items_df = pd.DataFrame(
        item_rows, columns=["order_id", "product_id", "qty", "unit_price"]
    )

    # Marketing spend by channel-month
    spend_rows = []
    months = pd.date_range(START, END, freq="MS")
    for m in months:
        for ch in ["Meta Ads", "Google"]:
            base = 180000 if ch == "Meta Ads" else 110000
            spend = base * float(rng.uniform(0.75, 1.35)) * (1 + (m.month % 6) * 0.03)
            # daily rows for a few days each month
            for d in range(1, 8):
                day = m + pd.Timedelta(days=d - 1)
                spend_rows.append([day.date(), ch, round(spend / 7, 2)])
    spend_df = pd.DataFrame(spend_rows, columns=["spend_dt", "channel", "spend_inr"])

    customers_df.to_csv(OUT / "customers.csv", index=False)
    products_df.to_csv(OUT / "products.csv", index=False)
    orders_df.to_csv(OUT / "orders.csv", index=False)
    items_df.to_csv(OUT / "order_items.csv", index=False)
    spend_df.to_csv(OUT / "marketing_spend.csv", index=False)

    print("Wrote CSVs to", OUT)
    print("customers", len(customers_df))
    print("products", len(products_df))
    print("orders", len(orders_df))
    print("order_items", len(items_df))
    print("marketing_spend", len(spend_df))


if __name__ == "__main__":
    main()
