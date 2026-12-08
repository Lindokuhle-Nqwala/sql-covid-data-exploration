# COVID-19 Data Exploration (SQL)

SQL Server analysis of COVID-19 cases, deaths and vaccinations from January 2020 to April 2021, with a focus on South Africa. The data is from [Our World in Data](https://ourworldindata.org/covid-deaths): 85,171 rows in two tables covering 210 countries.

The project started as Alex the Analyst's guided SQL project. While checking the results I found two calculation errors in the original queries, so I fixed those, added some data-quality checks and wrote five more analyses on South Africa, Africa and age.

![South Africa cases and deaths](images/south_africa_waves.svg)

## Errors I fixed

| Problem | Effect | Fix |
|---|---|---|
| Continent death totals used `MAX()` | Returned the worst single country instead of the continent total. Europe showed 127,775 deaths (the UK only) instead of 1,016,750 | Took each country's latest total in a CTE, then summed by continent |
| "% vaccinated" was a running total of `new_vaccinations` | That column counts doses, so some countries went over 100% (Gibraltar 182%, Israel 121%) | Used `people_vaccinated` for the share of people vaccinated |
| Aggregate rows mixed in with countries | "World", "Europe" and "European Union" showed up in country rankings | Filtered `continent IS NOT NULL` everywhere, including the temp table |
| Integer maths | `CONVERT(int, ...)` can overflow and integer division returns 0 | `CAST` to `bigint` for sums and `float` for divisions, with `NULLIF` to avoid dividing by zero |
| Very small countries at the top of per-capita rankings | Tiny populations distort the rates | Per-capita rankings only include countries with 1 million+ people |

## Findings (to 30 April 2021)

- 150.6 million cases and 3.18 million deaths worldwide, a case fatality rate of 2.1%.
- Hungary and Czechia had the highest death rates (about 2,850 and 2,730 per million). The US had the most deaths overall (576,000).
- South America had the highest death rate of any continent (1,562 per million). Africa had one of the lowest (91).
- South Africa had 1.58 million cases and 54,350 deaths, a case fatality rate of 3.4%.
- Among the 32 African countries with 10 million+ people, South Africa had the highest death rate (916 per million) but also by far the most testing (179 tests per 1,000 people), so part of the difference is that more cases were found.
- The second wave (Beta) was much worse than the first. Cases peaked at 19,042 a day on 11 January 2021, against 12,584 in July 2020, and deaths peaked at about 578 a day three days later.
- Only 0.5% of South Africans had received a vaccine dose by 30 April 2021, compared with 1.3% across Africa and 31% in North America.
- Countries where 15% or more of people are over 65 averaged 1,352 deaths per million, about 11 times the rate in countries where fewer than 5% are over 65.

## What I took from it

A query can run without errors and still be wrong, so I now check totals against a number I already know. It also pays to read what a column actually measures before building on it.

## Files

- `sql/covid_data_exploration.sql` - all queries (T-SQL)
- `results/` - query outputs as CSV
- `run_in_sqlite.py` - runs the same queries in SQLite if you don't have SQL Server
- `data/` - the two Excel files go here

## Running it

Download `CovidDeaths.xlsx` and `CovidVaccinations.xlsx` from [AlexTheAnalyst/PortfolioProjects](https://github.com/AlexTheAnalyst/PortfolioProjects) into `data/`.

SQL Server: import both files into a database called `PortfolioProject` and run the SQL file.
Without SQL Server: `pip install pandas openpyxl`, then `python run_in_sqlite.py`.
