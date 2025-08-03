DROP TABLE IF EXISTS layoffs_staging

CREATE TABLE layoffs_staging (
    company TEXT,
    location TEXT,
    industry TEXT,
    total_laid_off INT,
    percentage_laid_off text,
    date TEXT,
    stage TEXT,
    country TEXT,
    funds_raised_millions NUMERIC
);

-- View original data
SELECT * FROM layoffs_staging;

-- Step 1: Identify duplicates using CTE and ROW_NUMBER
WITH dupli_cte AS (
  SELECT *,
         ROW_NUMBER() OVER (
           PARTITION BY company, location, industry, total_laid_off,
                        percentage_laid_off, date, stage, country, funds_raised_millions
         ) AS row_num
  FROM layoffs_staging
)
SELECT * FROM dupli_cte WHERE row_num > 1;

-- Step 2: Create empty demo table for deduplicated data
CREATE TABLE layoffs_staging_demo AS
SELECT * FROM layoffs_staging WHERE 1 = 0;

-- Step 3: Add row_num column to store ROW_NUMBER output
ALTER TABLE layoffs_staging_demo
ADD COLUMN row_num INT;

-- Step 4: Insert deduplicated data with row_num
INSERT INTO layoffs_staging_demo
SELECT *,
       ROW_NUMBER() OVER (
         PARTITION BY company, location, industry, total_laid_off,
                      percentage_laid_off, date, stage, country, funds_raised_millions
       ) AS row_num
FROM layoffs_staging;

-- Step 5: Delete duplicate rows (keep only row_num = 1)
DELETE FROM layoffs_staging_demo
WHERE row_num > 1;

-- Verify no duplicates remain
SELECT * FROM layoffs_staging_demo WHERE row_num > 1;

-- Step 6: Standardize company names by trimming whitespace
UPDATE layoffs_staging_demo
SET company = TRIM(company);

-- Check distinct trimmed company names
SELECT DISTINCT TRIM(company)
FROM layoffs_staging_demo;

-- Step 7: Review and clean inconsistent industry values
SELECT DISTINCT industry
FROM layoffs_staging_demo
ORDER BY 1;

-- Standardize 'Crypto' industry labels
UPDATE layoffs_staging_demo
SET industry = 'Crypto'
WHERE industry LIKE 'Crypto%';

-- Step 8: Format 'date' column to proper DATE type
UPDATE layoffs_staging_demo
SET date = TO_DATE(date, '%d/%m/%y');

-- Alter column type to DATE
ALTER TABLE layoffs_staging_demo
ALTER COLUMN date TYPE DATE
USING TO_DATE(date, '%d/%m/%y');

-- Step 9: Clean invalid 'industry' entries
UPDATE layoffs_staging_demo
SET industry = NULL
WHERE TRIM(industry) = '' OR TRIM(industry) = '0';

-- Fill missing industries using matches from same company
UPDATE layoffs_staging_demo t1
SET industry = t2.industry
FROM layoffs_staging_demo t2
WHERE t1.company = t2.company
  AND t1.industry IS NULL
  AND t2.industry IS NOT NULL;

-- Step 10: Delete placeholder rows with 0 layoffs and 0%
DELETE FROM layoffs_staging_demo
WHERE (total_laid_off = 0 OR total_laid_off IS NULL)
  AND (percentage_laid_off = '0' OR percentage_laid_off IS NULL);

--- changing Type of percentage_laid_off
ALTER TABLE layoffs_staging_demo
ALTER COLUMN percentage_laid_off TYPE INT
USING NULLIF(TRIM(percentage_laid_off), '')::NUMERIC::INT;


-- Final cleanup: drop helper column
ALTER TABLE layoffs_staging_demo
DROP COLUMN row_num;

-- View final cleaned data
SELECT * FROM layoffs_staging_demo;







