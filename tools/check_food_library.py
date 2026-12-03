#!/usr/bin/env python3
"""Kiểm ngữ nghĩa thư viện món đã đóng gói (app/assets/food_library.db) so với công thức món Việt.

Chạy trong CI, không cần tải dữ liệu USDA:
  - Công thức chỉ "đã biết đường bổ sung" khi mọi nguyên liệu có lượng đều đã biết.
  - Công thức đã biết: lượng đường bổ sung mỗi 100 g bằng trung bình theo gam của nguyên liệu; chưa biết: không có dòng
    đường bổ sung (không ghi tổng dở).
"""
import json
import pathlib
import sqlite3
import sys

from food_coverage import nutrients_without_food_data

ROOT = pathlib.Path(__file__).resolve().parent.parent
DB_PATH = ROOT / "app/assets/food_library.db"
RECIPES_PATH = ROOT / "tools/data/vn_recipes.json"
MANIFEST_PATH = ROOT / "app/assets/food_library_manifest.json"
PACK_PATH = ROOT / "packages/health_engine/assets/reference_pack.json"

errors: list[str] = []


def err(msg: str) -> None:
    errors.append(msg)


def main() -> int:
    con = sqlite3.connect(f"file:{DB_PATH}?mode=ro", uri=True)
    recipes = json.loads(RECIPES_PATH.read_text(encoding="utf-8"))

    # Danh sách chất thiếu số liệu trong manifest khớp số đếm lại từ thư viện (đặc tả later-batch-1, mục 4).
    manifest = json.loads(MANIFEST_PATH.read_text(encoding="utf-8"))
    pack = json.loads(PACK_PATH.read_text(encoding="utf-8"))
    sparse = nutrients_without_food_data(con, pack)
    if manifest.get("nutrientsWithoutFoodData") != sparse:
        err(f"manifest nutrientsWithoutFoodData={manifest.get('nutrientsWithoutFoodData')} nhưng đếm lại ra {sparse}")

    def food(fid: str):
        return con.execute("SELECT added_sugar_known FROM foods WHERE id = ?", (fid,)).fetchone()

    def added_sugar(fid: str):
        row = con.execute(
            "SELECT amount FROM food_nutrients_per_100g WHERE food_id = ? AND nutrient_id = 'addedSugar'", (fid,)
        ).fetchone()
        return None if row is None else row[0]

    for rec in recipes:
        rid = f"recipe:{rec['slug']}"
        row = food(rid)
        if row is None:
            err(f"{rid}: không có trong thư viện")
            continue
        ings = [i for i in rec["ingredients"] if i["grams"] > 0]
        total = sum(i["grams"] for i in rec["ingredients"])
        known_ings = []
        all_known = True
        for i in ings:
            fr = food(f"usda:{i['fdcId']}")
            if fr is None:
                err(f"{rid}: thiếu nguyên liệu usda:{i['fdcId']}")
                all_known = False
                continue
            if fr[0] != 1:
                all_known = False
            known_ings.append(i)
        recipe_known = row[0] == 1
        if recipe_known != all_known:
            err(f"{rid}: added_sugar_known={row[0]} nhưng nguyên liệu {'đều' if all_known else 'không đều'} đã biết")
        got = added_sugar(rid)
        if all_known:
            want = sum((added_sugar(f"usda:{i['fdcId']}") or 0.0) * i["grams"] / total for i in known_ings)
            if got is None or abs(got - want) > 1e-3:
                err(f"{rid}: đường bổ sung {got} g/100 g, mong {want:.5f}")
        elif got is not None:
            err(f"{rid}: chưa rõ đường bổ sung nhưng vẫn có dòng {got} g/100 g")

    if errors:
        print("THƯ VIỆN MÓN LỖI:")
        for e in errors:
            print("  -", e)
        return 1
    known = sum(1 for r in recipes if food(f"recipe:{r['slug']}")[0] == 1)
    print(f"Thư viện món OK: {len(recipes)} công thức, {known} đã biết đường bổ sung")
    return 0


if __name__ == "__main__":
    sys.exit(main())
