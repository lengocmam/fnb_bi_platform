"""
Sinh dữ liệu giả lập cho chuỗi F&B - mô phỏng nguồn dữ liệu từ POS / ERP / CRM / Google Sheets
Output: CSV files trong /home/claude/fnb_bi_platform/data/
"""
import random
import numpy as np
import pandas as pd
from faker import Faker
from datetime import datetime, timedelta

fake = Faker("vi_VN")
random.seed(42)
np.random.seed(42)

N_STORES = 20
N_PRODUCTS = 300
N_CUSTOMERS = 100_000
N_EMPLOYEES = 120
N_SALES_LINES = 300_000
START_DATE = datetime(2024, 1, 1)
END_DATE = datetime(2025, 12, 31)

PROVINCES = ["Hà Nội", "TP.HCM", "Đà Nẵng", "Cần Thơ", "Hải Phòng", "Nha Trang",
             "Bình Dương", "Đồng Nai", "Huế", "Vũng Tàu"]
CATEGORIES = {
    "Burger": ["Beef Burger", "Chicken Burger", "Cheese Burger", "Double Burger"],
    "Pizza": ["Pepperoni Pizza", "Cheese Pizza", "Seafood Pizza", "Hawaiian Pizza"],
    "Drinks": ["Coke", "Pepsi", "Sprite", "Iced Tea", "Fresh Orange Juice", "Coffee"],
    "Coffee": ["Espresso", "Latte", "Cappuccino", "Black Coffee", "Milk Coffee"],
    "Dessert": ["Cheesecake", "Tiramisu", "Ice Cream", "Cookie", "Brownie"],
    "Snack": ["French Fries", "Chicken Wings", "Onion Rings", "Nachos"],
    "Main Course": ["Fried Rice", "Grilled Chicken", "Pasta", "Steak", "Noodle Soup"],
}
MEMBER_LEVELS = ["Bronze", "Silver", "Gold", "VIP"]
POSITIONS = ["Cashier", "Chef", "Waiter", "Store Manager", "Barista"]

# ---------- 1. DIM STORE ----------
stores = pd.DataFrame({
    "store_id": [f"ST{str(i).zfill(3)}" for i in range(1, N_STORES + 1)],
    "store_name": [f"Chi nhánh {fake.city_prefix()} {i}" for i in range(1, N_STORES + 1)],
    "province": [random.choice(PROVINCES) for _ in range(N_STORES)],
    "open_date": [fake.date_between(start_date="-5y", end_date="-1y") for _ in range(N_STORES)],
})
stores.to_csv("data/store.csv", index=False)

# ---------- 2. DIM PRODUCT ----------
product_rows = []
pid = 1
all_products = []
for cat, items in CATEGORIES.items():
    all_products.extend([(cat, i) for i in items])
# nhân bản để đủ 300 SKU (biến thể theo size / topping)
while len(product_rows) < N_PRODUCTS:
    cat, name = random.choice(all_products)
    variant = random.choice(["", " (Size L)", " (Size M)", " - Extra Cheese", " - Spicy"])
    cost = round(random.uniform(8_000, 60_000), -2)
    price = round(cost * random.uniform(1.4, 2.2), -2)
    product_rows.append({
        "product_id": f"P{str(pid).zfill(4)}",
        "product_name": f"{name}{variant}",
        "category": cat,
        "brand": "House Brand",
        "cost": cost,
        "price": price,
    })
    pid += 1
products = pd.DataFrame(product_rows).drop_duplicates(subset="product_name").reset_index(drop=True)
products["product_id"] = [f"P{str(i+1).zfill(4)}" for i in range(len(products))]
products.to_csv("data/product.csv", index=False)

# ---------- 3. DIM CUSTOMER (CRM) ----------
customers = pd.DataFrame({
    "customer_id": [f"C{str(i).zfill(6)}" for i in range(1, N_CUSTOMERS + 1)],
    "customer_name": [fake.name() for _ in range(N_CUSTOMERS)],
    "gender": [random.choice(["Male", "Female"]) for _ in range(N_CUSTOMERS)],
    "birthday": [fake.date_of_birth(minimum_age=16, maximum_age=65) for _ in range(N_CUSTOMERS)],
    "province": [random.choice(PROVINCES) for _ in range(N_CUSTOMERS)],
    "member_level": np.random.choice(MEMBER_LEVELS, N_CUSTOMERS, p=[0.5, 0.3, 0.15, 0.05]),
    "signup_date": [fake.date_between(start_date="-3y", end_date="today") for _ in range(N_CUSTOMERS)],
})
customers.to_csv("data/customer.csv", index=False)

# ---------- 4. DIM EMPLOYEE (ERP) ----------
employees = pd.DataFrame({
    "employee_id": [f"E{str(i).zfill(4)}" for i in range(1, N_EMPLOYEES + 1)],
    "employee_name": [fake.name() for _ in range(N_EMPLOYEES)],
    "store_id": [random.choice(stores["store_id"]) for _ in range(N_EMPLOYEES)],
    "position": [random.choice(POSITIONS) for _ in range(N_EMPLOYEES)],
    "hire_date": [fake.date_between(start_date="-4y", end_date="today") for _ in range(N_EMPLOYEES)],
})
employees.to_csv("data/employee.csv", index=False)

# ---------- 5. FACT SALES (POS) - có chủ đích "bẩn" 1 chút để dbt clean ----------
def dirty_name(name):
    """random noise giống dữ liệu POS thực tế: khoảng trắng thừa, chữ hoa/thường lẫn lộn"""
    r = random.random()
    if r < 0.05:
        return name.upper()
    if r < 0.10:
        return "  " + name.lower() + "  "
    return name

sales_rows = []
date_range_days = (END_DATE - START_DATE).days
n_invoices = N_SALES_LINES // 2  # trung bình ~2 dòng / hóa đơn

for inv in range(1, n_invoices + 1):
    invoice_id = f"INV{str(inv).zfill(7)}"
    store = random.choice(stores["store_id"])
    customer = random.choice(customers["customer_id"]) if random.random() > 0.15 else None  # 15% khách vãng lai
    inv_date = START_DATE + timedelta(days=random.randint(0, date_range_days),
                                       hours=random.randint(7, 22), minutes=random.randint(0, 59))
    n_lines = random.choice([1, 1, 2, 2, 3])
    chosen_products = products.sample(n_lines)
    for _, prod in chosen_products.iterrows():
        qty = random.choice([1, 1, 1, 2, 2, 3])
        discount = random.choice([0, 0, 0, 0.05, 0.1]) if random.random() < 0.2 else 0
        sales_rows.append({
            "invoice_id": invoice_id,
            "store_id": store,
            "customer_id": customer,
            "product_id": prod["product_id"],
            "product_name_raw": dirty_name(prod["product_name"]),  # tên "bẩn" như dữ liệu POS thật
            "quantity": qty,
            "unit_price": prod["price"],
            "discount_pct": discount,
            "sale_datetime": inv_date.strftime("%Y-%m-%d %H:%M:%S"),
        })
    if len(sales_rows) >= N_SALES_LINES:
        break

sales = pd.DataFrame(sales_rows)
sales.to_csv("data/sales.csv", index=False)

# ---------- 6. INVENTORY (ERP) ----------
inventory_rows = []
for store in stores["store_id"]:
    for _, prod in products.iterrows():
        received = random.randint(50, 500)
        sold = random.randint(0, received)
        inventory_rows.append({
            "store_id": store,
            "product_id": prod["product_id"],
            "stock_date": fake.date_between(start_date="-30d", end_date="today"),
            "received_qty": received,
            "sold_qty": sold,
            "remaining_qty": received - sold,
        })
inventory = pd.DataFrame(inventory_rows)
inventory.to_csv("data/inventory.csv", index=False)

print("=== DATA GENERATION SUMMARY ===")
print(f"stores.csv      : {len(stores):>8,} rows")
print(f"product.csv     : {len(products):>8,} rows")
print(f"customer.csv    : {len(customers):>8,} rows")
print(f"employee.csv    : {len(employees):>8,} rows")
print(f"sales.csv       : {len(sales):>8,} rows")
print(f"inventory.csv   : {len(inventory):>8,} rows")
