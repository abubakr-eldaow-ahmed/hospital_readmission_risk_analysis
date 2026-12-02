CREATE DATABASE hospital_readmissions;
USE hospital_readmissions;

SELECT COUNT(*)
 FROM diabetic_data_raw
;
SELECT * 
FROM diabetic_data_raw
LIMIT 20
;

##Data Cleaning
#1_Replace ? with NULL

SET SQL_SAFE_UPDATES = 0;

UPDATE diabetic_data_raw
SET weight = NULLIF(weight,'?'),
	race = NULLIF(race,'?'),
    payer_code = NULLIF(payer_code,'?'),
    medical_specialty = NULLIF(medical_specialty,'?')
    ;
    #NULL %
    SELECT 
		ROUND(SUM(weight IS NULL) / COUNT(*) * 100,1) AS null_weight_pct,
        ROUND(SUM(race IS NULL) / COUNT(*) * 100,1) AS null_race_pct,
        ROUND(SUM(payer_code IS NULL) / COUNT(*) * 100,1) AS null_payer_code_pct,
        ROUND(SUM(medical_specialty IS NULL) / COUNT(*) *100, 1) AS null_medical_specialty
	FROM diabetic_data_raw;
    
    #2_Duplicates
    
    SELECT 
		patient_nbr,
        COUNT(*) AS total_encounters
	FROM diabetic_data_raw
    GROUP BY patient_nbr
    ORDER BY total_encounters DESC
    LIMIT 10;
    
   CREATE TABLE diabetic_data_dedup AS
   SELECT d.*
   FROM diabetic_data_raw AS d
   JOIN( SELECT 
		patient_nbr,
        MIN(encounter_id) as first_encounter
	FROM diabetic_data_raw
    GROUP BY patient_nbr) AS first_enc
    ON d.patient_nbr = first_enc.patient_nbr
    AND d.encounter_id = first_enc.first_encounter;
    
    SELECT COUNT(*) FROM diabetic_data_dedup;
    
    ##3_Remove pt discharge_disposition_id those can't be readmitted
SELECT 
	discharge_disposition_id,
	COUNT(*) encounter_count
FROM diabetic_data_dedup
GROUP BY discharge_disposition_id
ORDER BY encounter_count DESC;

SELECT *
FROM discharge_disposition_id;

SELECT *
FROM discharge_disposition_id
WHERE description LIKE '%hospice%' OR description LIKE '%Expired%' OR description LIKE '%deceased%'
;

#11,12,13,14,19,20,21
SET SQL_SAFE_UPDATES = 0;

DELETE FROM diabetic_data_dedup
WHERE discharge_disposition_id IN (11,12,13,14,19,20,21);

SELECT 
	COUNT(*)
FROM diabetic_data_dedup;

#4_Create numeric midpoint age column to use in sorting
ALTER TABLE diabetic_data_dedup ADD COLUMN age_midpoint INT;
UPDATE diabetic_data_dedup
SET age_midpoint = CASE 
	WHEN age = '[0-10)' THEN 5
    WHEN age = '[10-20)' THEN 15
    WHEN age = '[20-30)' THEN 25
    WHEN age = '[30-40)' THEN 35
    WHEN age = '[40-50)' THEN 45
    WHEN age = '[50-60)' THEN 55
    WHEN age = '[60-70)' THEN 65
    WHEN age = '[70-80)' THEN 75
    WHEN age = '[80-90)' THEN 85
    WHEN age = '[90-100)' THEN 95
END;

##Exploratory Analysis
#encounters per readmitted category 
SELECT 
	readmitted,
    COUNT(*) AS encounter_count,
    ROUND(COUNT(*) / (SELECT COUNT(*) FROM diabetic_data_dedup) * 100,1) AS pct_of_total
FROM diabetic_data_dedup
GROUP BY readmitted
ORDER BY encounter_count DESC;

##readmission within 30 days per age group
SELECT 
	age,
    age_midpoint,
    COUNT(*) AS total_encounters,
    SUM(readmitted = '<30') AS readmitted_under_30,
    ROUND(SUM(readmitted = '<30') / COUNT(*) * 100,1) AS readmission_rate_30
FROM diabetic_data_dedup
GROUP BY age, age_midpoint
ORDER BY age_midpoint;

##readmissions per admission type
SELECT 
	m.description AS admission_type,
    COUNT(*) AS total_encounters,
    SUM(readmitted = '<30') AS readmitted_under_30,
    ROUND(SUM(d.readmitted = '<30') / COUNT(*) * 100 , 1) AS readmission_rate_30
FROM diabetic_data_dedup AS d
JOIN admission_source_id AS m
ON d.admission_source_id = m.admission_source_id
GROUP BY admission_type
ORDER BY readmission_rate_30 DESC;

##

WITH patient_risk_base AS (
	SELECT 
		encounter_id,
        patient_nbr,
        time_in_hospital,
        age_midpoint,
        num_lab_procedures,
		number_diagnoses,
		num_medications,  
		number_outpatient,  
		number_emergency,
		number_inpatient,
        diag_1,
        readmitted,
        CASE WHEN readmitted = '<30' THEN 1 ELSE 0 END AS is_readmitted_30
	FROM diabetic_data_dedup)
SELECT * FROM patient_risk_base LIMIT 20;

##heavies medications load for each patient within age group

WITH patient_risk_base AS (
	SELECT 
		encounter_id,
        age_midpoint,
        num_medications,
        readmitted
	FROM diabetic_data_dedup)
SELECT 
	encounter_id,
    age_midpoint,
    num_medications,
	RANK() OVER(PARTITION BY age_midpoint ORDER BY num_medications DESC) AS med_rank_age_group
FROM patient_risk_base
ORDER BY age_midpoint
;

##history of hospitalization analysis

WITH patient_risk_base AS (
	SELECT 
		encounter_id, patient_nbr, readmitted,
        CASE WHEN readmitted = '<30' THEN 1 ELSE 0 eND AS is_readmitted_30
	FROM diabetic_data_dedup
)
SELECT 
	encounter_id,
    number_inpatient,
    NTILE(4) OVER (ORDER BY number_inpatient DESC) AS risk_quartile
FROM diabetic_data_dedup;
 
 
 ##risk tiers categorization 
 
SELECT 
	encounter_id,
    num_medications,
    CASE 
		WHEN num_medications <= 10 THEN 'Low'
        WHEN num_medications BETWEEN 11 AND 20 THEN 'Medium'
        ELSE 'High'
	END AS medications_burden_tier,
    CASE
		WHEN number_diagnoses <= 5 THEN 'Low complexity'
        WHEN number_diagnoses BETWEEN 6 AND 9 THEN 'Moderate complexity'
        ELSE 'High complexity'
	END AS diagnoses_complexity_tier
FROM diabetic_data_dedup;



##Finding 1. Top diagnosis categories driving readmission.

WITH diag_categorized AS (
	SELECT 
		encounter_id,
        readmitted,
        CASE 
			WHEN diag_1 LIKE '250%' THEN 'diabetes'
			WHEN CAST(LEFT(diag_1, 3) AS UNSIGNED) BETWEEN 390 AND 459 THEN 'Circulatory'
			WHEN CAST(LEFT(diag_1, 3) AS UNSIGNED) BETWEEN 460 AND 519 THEN 'Respiratory'
			WHEN CAST(LEFT(diag_1, 3) AS UNSIGNED) BETWEEN 520 AND 579 THEN 'Digestive'
			WHEN CAST(LEFT(diag_1, 3) AS UNSIGNED) BETWEEN 580 AND 629 THEN 'Genitourinary'
			WHEN CAST(LEFT(diag_1, 3) AS UNSIGNED) BETWEEN 800 AND 999 THEN 'Injury'
        ELSE 'Other'
    END AS diagnosis_category,
    CASE WHEN readmitted = '<30' THEN 1 ELSE 0 END AS is_readmitted_30
    FROM diabetic_data_dedup
    WHERE diag_1 IS NOT NULL
)
SELECT 
	diagnosis_category,
	COUNT(*) AS total_encounters,
	ROUND(AVG(is_readmitted_30) *100,1) AS readmission_rate_pct
FROM diag_categorized
GROUP BY diagnosis_category
HAVING AVG(is_readmitted_30) > (
	SELECT AVG(is_readmitted_30) FROM diag_categorized
)
ORDER BY readmission_rate_pct DESC;




##Finding 2. Does a medication change at discharge affect readmission ?

SELECT
	`change`,
    COUNT(*) AS total_encounters,
    ROUND(SUM(readmitted = '<30') /COUNT(*) * 100,1) AS readmission_rate_pct
FROM diabetic_data_dedup
GROUP BY `change`;
    
    
##Finding 3. Discharge disposition impact.

SELECT
	m.description as discarge_disposition,
    COUNT(*) AS total_encounters,
    ROUND(SUM(d.readmitted = '<30') /COUNT(*) * 100,1) AS readmission_rate_pct
FROM diabetic_data_dedup AS d
JOIN discharge_disposition_id AS m
ON d.discharge_disposition_id = m.discharge_disposition_id
GROUP BY m.description
HAVING COUNT(*) > 100
ORDER BY readmission_rate_pct DESC
LIMIT 20;
    
	
##Finding 4. A1C testing and readmission.

SELECT 
	A1Cresult,
    COUNT(*) AS total_encounters,
    ROUND(SUM(readmitted = '<30') /COUNT(*) * 100,1) AS readmission_rate_pct
FROM diabetic_data_dedup
GROUP BY A1Cresult; 
    





















    
		

        
		
