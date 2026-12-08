/*
=====================================================================
 COVID-19 Data Exploration (SQL Server / T-SQL)
 Data: Our World in Data, 1 Jan 2020 to 30 Apr 2021 (85,171 rows)
 Tables: PortfolioProject..CovidDeaths, PortfolioProject..CovidVaccinations

 Skills used: Joins, CTEs, Temp Tables, Window Functions (SUM OVER,
 RANK, LAG), Aggregate Functions, CASE, Views, Converting Data Types

 Notes on data quality (fixed in this version):
 - Rows where continent IS NULL are aggregates ("World", "Europe",
   "European Union", "International"), not countries. They are
   excluded from country-level queries to avoid double counting.
 - total_deaths / total_cases are cumulative, so MAX() per country
   gives the latest total. Continent totals must SUM those country
   totals; MAX() per continent only returns the single worst country.
 - new_vaccinations counts DOSES. A rolling sum of doses can exceed
   100% of the population, so "% of people vaccinated" uses the
   people_vaccinated column instead.
 - Divisions use CAST(... AS float) and NULLIF(..., 0) to avoid
   integer division and divide-by-zero errors; sums use BIGINT.
=====================================================================
*/


-- =====================================================================
-- 1. First look at the data
-- =====================================================================

SELECT location, date, total_cases, new_cases, total_deaths, population
FROM PortfolioProject..CovidDeaths
WHERE continent IS NOT NULL
ORDER BY location, date;


-- =====================================================================
-- 2. Total cases vs total deaths (case fatality rate) in South Africa
--    Likelihood of dying if you contracted COVID in South Africa
-- =====================================================================

SELECT location, date, total_cases, total_deaths,
       CAST(total_deaths AS float) / NULLIF(total_cases, 0) * 100 AS DeathPercentage
FROM PortfolioProject..CovidDeaths
WHERE location = 'South Africa'
ORDER BY date;


-- =====================================================================
-- 3. Total cases vs population in South Africa
--    Percentage of the population with a confirmed infection
-- =====================================================================

SELECT location, date, population, total_cases,
       CAST(total_cases AS float) / population * 100 AS PercentPopulationInfected
FROM PortfolioProject..CovidDeaths
WHERE location = 'South Africa'
ORDER BY date;


-- =====================================================================
-- 4. Countries with the highest infection rate compared to population
--    (fix: continent filter added so "World"/"Europe" rows are excluded)
-- =====================================================================

SELECT location, population,
       MAX(total_cases) AS HighestInfectionCount,
       MAX(CAST(total_cases AS float) / population) * 100 AS PercentPopulationInfected
FROM PortfolioProject..CovidDeaths
WHERE continent IS NOT NULL
GROUP BY location, population
ORDER BY PercentPopulationInfected DESC;


-- =====================================================================
-- 5. Countries with the highest death count
-- =====================================================================

SELECT location, MAX(CAST(total_deaths AS bigint)) AS TotalDeathCount
FROM PortfolioProject..CovidDeaths
WHERE continent IS NOT NULL
GROUP BY location
ORDER BY TotalDeathCount DESC;


-- =====================================================================
-- 6. Countries with the highest death count per million people
--    (fairer comparison than raw counts)
-- =====================================================================

SELECT location, population,
       MAX(CAST(total_deaths AS bigint)) AS TotalDeathCount,
       MAX(CAST(total_deaths AS float)) / population * 1000000 AS DeathsPerMillion
FROM PortfolioProject..CovidDeaths
WHERE continent IS NOT NULL
  AND population >= 1000000          -- ignore micro-states with tiny denominators
GROUP BY location, population
ORDER BY DeathsPerMillion DESC;


-- =====================================================================
-- 7. Death count by continent
--    FIX: take each country's latest total first, then SUM per continent.
--    (MAX by continent only returns the worst single country.)
-- =====================================================================

WITH CountryTotals AS (
    SELECT continent, location, population,
           MAX(CAST(total_deaths AS bigint)) AS CountryDeaths,
           MAX(CAST(total_cases  AS bigint)) AS CountryCases
    FROM PortfolioProject..CovidDeaths
    WHERE continent IS NOT NULL
    GROUP BY continent, location, population
)
SELECT continent,
       SUM(CountryDeaths) AS TotalDeathCount,
       SUM(CountryCases)  AS TotalCaseCount,
       CAST(SUM(CountryDeaths) AS float) / SUM(population) * 1000000 AS DeathsPerMillion
FROM CountryTotals
GROUP BY continent
ORDER BY TotalDeathCount DESC;


-- =====================================================================
-- 8. Global numbers
-- =====================================================================

SELECT SUM(CAST(new_cases  AS bigint)) AS total_cases,
       SUM(CAST(new_deaths AS bigint)) AS total_deaths,
       CAST(SUM(new_deaths) AS float) / NULLIF(SUM(new_cases), 0) * 100 AS DeathPercentage
FROM PortfolioProject..CovidDeaths
WHERE continent IS NOT NULL;


-- =====================================================================
-- 9. Total population vs vaccinations: rolling count of DOSES given
-- =====================================================================

SELECT dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations,
       SUM(CAST(vac.new_vaccinations AS bigint))
           OVER (PARTITION BY dea.location ORDER BY dea.date) AS RollingDosesGiven
FROM PortfolioProject..CovidDeaths dea
JOIN PortfolioProject..CovidVaccinations vac
    ON  dea.location = vac.location
    AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL
ORDER BY dea.location, dea.date;


-- =====================================================================
-- 10. CTE: doses per 100 people vs % of people actually vaccinated
--     Shows why doses must not be read as "people vaccinated":
--     Gibraltar reaches 182 doses per 100 people.
-- =====================================================================

WITH PopvsVac (Continent, Location, Date, Population, New_Vaccinations, RollingDosesGiven, PeopleVaccinated) AS (
    SELECT dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations,
           SUM(CAST(vac.new_vaccinations AS bigint))
               OVER (PARTITION BY dea.location ORDER BY dea.date),
           vac.people_vaccinated
    FROM PortfolioProject..CovidDeaths dea
    JOIN PortfolioProject..CovidVaccinations vac
        ON  dea.location = vac.location
        AND dea.date     = vac.date
    WHERE dea.continent IS NOT NULL
)
SELECT Location, Population,
       MAX(CAST(RollingDosesGiven AS float)) / Population * 100 AS DosesPer100People,
       MAX(CAST(PeopleVaccinated  AS float)) / Population * 100 AS PercentPeopleVaccinated
FROM PopvsVac
WHERE Population >= 1000000
GROUP BY Location, Population
ORDER BY PercentPeopleVaccinated DESC;


-- =====================================================================
-- 11. Temp table: latest vaccination status per country
-- =====================================================================

DROP TABLE IF EXISTS #PercentPopulationVaccinated;
CREATE TABLE #PercentPopulationVaccinated (
    Continent                   nvarchar(255),
    Location                    nvarchar(255),
    Population                  numeric,
    PeopleVaccinated            numeric,
    PeopleFullyVaccinated       numeric,
    PercentPeopleVaccinated     float,
    PercentFullyVaccinated      float
);

INSERT INTO #PercentPopulationVaccinated
SELECT dea.continent, dea.location, dea.population,
       MAX(vac.people_vaccinated),
       MAX(vac.people_fully_vaccinated),
       MAX(CAST(vac.people_vaccinated       AS float)) / dea.population * 100,
       MAX(CAST(vac.people_fully_vaccinated AS float)) / dea.population * 100
FROM PortfolioProject..CovidDeaths dea
JOIN PortfolioProject..CovidVaccinations vac
    ON  dea.location = vac.location
    AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL          -- fix: filter was commented out
GROUP BY dea.continent, dea.location, dea.population;

-- Vaccination coverage by continent (population-weighted, countries that report the figure)
SELECT Continent,
       COUNT(*) AS CountriesReporting,
       CAST(SUM(PeopleVaccinated) AS float) / SUM(Population) * 100 AS PercentPeopleVaccinated
FROM #PercentPopulationVaccinated
WHERE PeopleVaccinated IS NOT NULL
GROUP BY Continent
ORDER BY PercentPeopleVaccinated DESC;


-- =====================================================================
-- 12. South Africa: the three waves
--     Peak 7-day average of new cases, found with a window function
-- =====================================================================

WITH SA AS (
    SELECT date, new_cases, new_deaths,
           AVG(CAST(new_cases  AS float)) OVER (ORDER BY date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS Cases7DayAvg,
           AVG(CAST(new_deaths AS float)) OVER (ORDER BY date ROWS BETWEEN 6 PRECEDING AND CURRENT ROW) AS Deaths7DayAvg
    FROM PortfolioProject..CovidDeaths
    WHERE location = 'South Africa'
),
Waves AS (
    SELECT *,
           CASE WHEN date <  '2020-10-01' THEN 'Wave 1 (2020 winter)'
                WHEN date <  '2021-04-01' THEN 'Wave 2 (Beta, summer 2020/21)'
                ELSE 'Start of wave 3 (Apr 2021)' END AS Wave
    FROM SA
),
Ranked AS (
    SELECT *, RANK() OVER (PARTITION BY Wave ORDER BY Cases7DayAvg DESC) AS rnk
    FROM Waves
)
SELECT Wave, date AS PeakDate,
       ROUND(Cases7DayAvg, 0)  AS PeakCases7DayAvg,
       ROUND(Deaths7DayAvg, 0) AS Deaths7DayAvgOnPeakDay
FROM Ranked
WHERE rnk = 1
ORDER BY PeakDate;


-- =====================================================================
-- 13. South Africa vs other African countries (population >= 10 million)
-- =====================================================================

WITH Africa AS (
    SELECT dea.location, dea.population,
           MAX(CAST(dea.total_cases  AS float)) / dea.population * 100     AS PercentInfected,
           MAX(CAST(dea.total_deaths AS float)) / dea.population * 1000000 AS DeathsPerMillion,
           MAX(CAST(dea.total_deaths AS float)) / NULLIF(MAX(dea.total_cases), 0) * 100 AS CaseFatalityRate,
           MAX(CAST(vac.total_tests  AS float)) / dea.population * 1000    AS TestsPerThousand
    FROM PortfolioProject..CovidDeaths dea
    JOIN PortfolioProject..CovidVaccinations vac
        ON  dea.location = vac.location
        AND dea.date     = vac.date
    WHERE dea.continent = 'Africa'
      AND dea.population >= 10000000
    GROUP BY dea.location, dea.population
)
SELECT location, PercentInfected, DeathsPerMillion, CaseFatalityRate, TestsPerThousand,
       RANK() OVER (ORDER BY DeathsPerMillion DESC) AS DeathRateRank
FROM Africa
ORDER BY DeathsPerMillion DESC;


-- =====================================================================
-- 14. Do older populations have higher death rates?
--     Countries grouped by share of population aged 65+
-- =====================================================================

WITH CountryStats AS (
    SELECT dea.location, dea.population,
           MAX(vac.aged_65_older) AS aged_65_older,
           MAX(CAST(dea.total_deaths AS float)) / dea.population * 1000000 AS DeathsPerMillion
    FROM PortfolioProject..CovidDeaths dea
    JOIN PortfolioProject..CovidVaccinations vac
        ON  dea.location = vac.location
        AND dea.date     = vac.date
    WHERE dea.continent IS NOT NULL
      AND dea.population >= 1000000
    GROUP BY dea.location, dea.population
)
SELECT CASE WHEN aged_65_older < 5  THEN '1. Under 5% aged 65+'
            WHEN aged_65_older < 10 THEN '2. 5-10% aged 65+'
            WHEN aged_65_older < 15 THEN '3. 10-15% aged 65+'
            ELSE                         '4. 15%+ aged 65+' END AS AgeGroup,
       COUNT(*) AS Countries,
       ROUND(AVG(DeathsPerMillion), 0) AS AvgDeathsPerMillion
FROM CountryStats
WHERE aged_65_older IS NOT NULL
  AND DeathsPerMillion IS NOT NULL
GROUP BY CASE WHEN aged_65_older < 5  THEN '1. Under 5% aged 65+'
              WHEN aged_65_older < 10 THEN '2. 5-10% aged 65+'
              WHEN aged_65_older < 15 THEN '3. 10-15% aged 65+'
              ELSE                         '4. 15%+ aged 65+' END
ORDER BY AgeGroup;


-- =====================================================================
-- 15. View for later visualisations (Tableau / Power BI)
-- =====================================================================
GO
CREATE VIEW PercentPopulationVaccinated AS
SELECT dea.continent, dea.location, dea.date, dea.population, vac.new_vaccinations,
       SUM(CAST(vac.new_vaccinations AS bigint))
           OVER (PARTITION BY dea.location ORDER BY dea.date) AS RollingDosesGiven,
       vac.people_vaccinated,
       CAST(vac.people_vaccinated AS float) / dea.population * 100 AS PercentPeopleVaccinated
FROM PortfolioProject..CovidDeaths dea
JOIN PortfolioProject..CovidVaccinations vac
    ON  dea.location = vac.location
    AND dea.date     = vac.date
WHERE dea.continent IS NOT NULL;
GO
