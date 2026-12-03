"""Độ phủ số liệu của thư viện món theo từng chất (quy tắc của app, không phải chuẩn dinh dưỡng).

Chất trong gói dữ liệu mà dưới 5% số món có lượng lớn hơn 0 thì app không hiện "0 / … · 0%" như thể người dùng ăn
thiếu (đặc tả later-batch-1, mục 4). Dùng chung cho build_food_library.py (ghi manifest) và check_food_library.py
(đếm lại trong CI).
"""
import sqlite3

# Ngưỡng của app (chủ dự án duyệt 03/12/2026).
SPARSE_COVERAGE = 0.05


def nutrients_without_food_data(con: sqlite3.Connection, pack: dict) -> list[str]:
    """Id các chất trong gói (theo thứ tự trong gói) có số liệu ở dưới SPARSE_COVERAGE số món."""
    food_count = con.execute("SELECT COUNT(*) FROM foods").fetchone()[0]
    counts = dict(
        con.execute(
            "SELECT nutrient_id, COUNT(DISTINCT food_id) FROM food_nutrients_per_100g WHERE amount > 0 "
            "GROUP BY nutrient_id"
        ).fetchall()
    )
    return [n["id"] for n in pack["nutrients"] if counts.get(n["id"], 0) < SPARSE_COVERAGE * food_count]
