# 🦠 COVID-19 Data Exploration with SQL

Exploring global COVID-19 deaths, infections and vaccinations, with a focus on **South Africa**, using SQL Server (T-SQL).

**Data:** [Our World in Data](https://ourworldindata.org/covid-deaths), 1 Jan 2020 to 30 Apr 2021: 85,171 rows across 2 tables covering 210 countries.

> **Why this project:** I spent five years as a lab technical signatory, checking that results made sense before anyone relied on them. I applied the same habit here.
>
> This project began as Alex the Analyst's guided SQL portfolio project. I then **fixed two calculation errors** in the original queries, added data-quality handling, and **extended it with 5 new analyses** focused on South Africa, Africa and age demographics.

![South Africa waves](images/south_africa_waves.jpg)

## 🧰 Skills shown

Joins · CTEs · temp tables · window functions (`SUM() OVER`, rolling `AVG() OVER ... ROWS BETWEEN`, `RANK`) · aggregates · `CASE` · views · data-type conversion (`CAST`, `NULLIF`) · **finding and fixing data-quality errors**

## 💡 What I learned

- A query can run without errors and still give the wrong answer. Always sanity-check results against a known total.
- Know what a column actually measures: `new_vaccinations` counts doses, not people.
- Aggregate rows ("World", continents) hidden in a country table will silently double-count.

## 🔧 What I fixed in the original queries

| Problem | Why it mattered | Fix |
|---|---|---|
| **Continent death totals used `MAX()`** | It returned the single worst country, not the continent: Europe showed **127,775** deaths (the UK alone) instead of **1,016,750** | Took each country's latest total in a CTE, then `SUM`med per continent |
| **"% vaccinated" was a rolling sum of `new_vaccinations`** | That column counts *doses*, so countries passed 100%: Gibraltar reached **182%** and Israel **121%** | Used `people_vaccinated` for % of people, and kept doses as a separate "doses per 100 people" measure |
| Aggregate rows mixed in with countries | "World", "Europe" and "European Union" appeared in the country rankings | Filtered `continent IS NOT NULL` everywhere, including the temp table, where the filter was commented out |
| Integer maths and overflow risk | `CONVERT(int, …)` sums can overflow, and integer division returns 0 | `CAST(… AS bigint)` for sums, `CAST(… AS float)` and `NULLIF(…, 0)` for divisions |
| Micro-states topping per-capita rankings | Tiny populations distort per-capita rates | Per-capita rankings limited to countries with 1 million+ people |

## 📊 Key findings (to 30 April 2021)

**Global**
- **150.6 million** cases and **3.18 million** deaths, a **2.1%** case fatality rate.
- **Hungary** and **Czechia** had the highest death rates (about 2,850 and 2,730 per million). The US had the most deaths in total (576k).
- **South America** had the highest death rate per million (1,562), and **Africa** one of the lowest (91).

**South Africa** 🇿🇦
- **1.58 million** cases (2.7% of the population) and **54,350** deaths, a **3.4%** case fatality rate.
- **The highest death rate per million (916) of the 32 African countries with 10 million+ people**, but also the most testing (179 tests per 1,000 people). Part of the gap is that South Africa simply detected more of its cases.
- **The Beta wave was deadlier than the first:** cases peaked at 19,042/day on 11 Jan 2021 (vs 12,584 in July 2020), and deaths peaked at about 578/day three days later, nearly double the first wave's peak.
- **Only 0.5% of people had received a vaccine dose** by 30 April 2021. Coverage was 1.3% across Africa and 31% in North America.

**Age**
- Countries where **15%+ of people are 65 or older averaged 1,352 deaths per million**, about **11 times** the rate in countries with under 5% aged 65+ (123 per million).

## 🔍 Example: the continent fix

```sql
WITH CountryTotals AS (
    SELECT continent, location, population,
           MAX(CAST(total_deaths AS bigint)) AS CountryDeaths
    FROM PortfolioProject..CovidDeaths
    WHERE continent IS NOT NULL
    GROUP BY continent, location, population
)
SELECT continent,
       SUM(CountryDeaths) AS TotalDeathCount,
       CAST(SUM(CountryDeaths) AS float) / SUM(population) * 1000000 AS DeathsPerMillion
FROM CountryTotals
GROUP BY continent
ORDER BY TotalDeathCount DESC;
```

## 📁 Files

```
├── data/                          put the 2 data files here (see below)
├── sql/covid_data_exploration.sql 15 sections of T-SQL, commented
├── results/                       query outputs (CSV)
├── images/                        chart
└── run_in_sqlite.py               runs everything without SQL Server
```

## ▶️ How to run it

**Get the data:** download `CovidDeaths.xlsx` and `CovidVaccinations.xlsx` from [AlexTheAnalyst/PortfolioProjects](https://github.com/AlexTheAnalyst/PortfolioProjects) and save them in `data/`.

**SQL Server:** create a database called `PortfolioProject`, import the two files as tables `CovidDeaths` and `CovidVaccinations` (in SSMS: right-click the database → Tasks → Import Data), then run `sql/covid_data_exploration.sql`.

**Without SQL Server:** `pip install pandas openpyxl` then `python run_in_sqlite.py`.

---
👤 **Lindokuhle Nqwala**, Data Analyst · [GitHub](https://github.com/Lindokuhle-Nqwala)
