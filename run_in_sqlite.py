"""Run the analysis without SQL Server.

Builds a SQLite database from the two data files in data/
(CovidDeaths.xlsx and CovidVaccinations.xlsx, or .csv versions), converts the few T-SQL-only bits
(PortfolioProject.., #temp tables, GO, BIGINT) and runs every query.
Each result is saved to results/.

Usage:  pip install pandas openpyxl
        python run_in_sqlite.py
"""
import re, sqlite3, pathlib
import pandas as pd

ROOT = pathlib.Path(__file__).parent
db = sqlite3.connect(":memory:")
for t in ["CovidDeaths", "CovidVaccinations"]:
    csv, xlsx = ROOT / "data" / f"{t}.csv", ROOT / "data" / f"{t}.xlsx"
    if csv.exists():
        df = pd.read_csv(csv)
    elif xlsx.exists():
        df = pd.read_excel(xlsx)
        df["date"] = pd.to_datetime(df["date"]).dt.strftime("%Y-%m-%d")
    else:
        raise SystemExit(f"Missing data/{t}.xlsx - see 'How to run it' in README.md")
    df.to_sql(t, db, index=False)
db.execute("CREATE INDEX i1 ON CovidDeaths(location, date)")
db.execute("CREATE INDEX i2 ON CovidVaccinations(location, date)")

sql = (ROOT / "sql" / "covid_data_exploration.sql").read_text(encoding="utf-8")
sql = re.sub(r"/\*.*?\*/", "", sql, flags=re.S)
sql = sql.replace("PortfolioProject..", "").replace("#", "tmp_").replace("\nGO", "\n")
sql = sql.replace("AS bigint", "AS integer")

out = ROOT / "results"; out.mkdir(exist_ok=True)
n = 0
for stmt in sql.split(";"):
    body = re.sub(r"--.*", "", stmt).strip()
    if not body:
        continue
    if re.match(r"(DROP|CREATE|INSERT)", body, re.I):
        db.execute(stmt)
        continue
    n += 1
    title = next((l[3:] for l in stmt.splitlines() if re.match(r"-- (\d+\.|Vacc)", l)), f"query {n}")
    df = pd.read_sql(stmt, db)
    if len(df) <= 1000:  # skip saving the very large row-level outputs
        df.to_csv(out / f"query_{n:02d}.csv", index=False)
    print(f"\n### {title}  ({len(df):,} rows)\n{df.head(10).to_string()}")
