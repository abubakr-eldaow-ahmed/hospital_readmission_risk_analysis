![hospital_readmission_risk_analysis
](10130.png)

## hospital readmission risk analysis



## Business problem:

Hospitals face financial penalties when patients readmitted within 30 days of leaving the hospital. This project looks at 10 years of data from 130 U.S hospitals to find which patients, diagnoses, and care patterns are linked to a higher risk of readmission. The goal is to help care teams identify high-risk patients, focus follow-up resources, and prevent avoidable readmissions.

## Data & Tools:

- **Dataset**: Diabetes 130-US Hospitals for Years 1999-2008 (UCI Machine Learning Repository, CC BY 4.0). ~100.000 patient encounters across 130 hospitals, 1999-2008
- **Database**: My SQL Workbench
- **Techniques Used**: CTEs, Window functions (RANK, NTILE), CASE-based risk tiering, correlated subqueries, and multi-table joins.

## Approach/Methodology
- **Cleaning**: Replace placeholder missing values with NULLS, removed a column with about 97% missing data. kept only encounter per patient to avoid duplicate bias, and removed patients who were inactive or were discharged to hospice.
- **Exploratory analysis**: Established baseline readmission rates by age, admission type, and diagnosis category.
- **Advanced analysis**: Built a reusable high-risk patient group with CTEs, applied window function to rank patients by risk, grouped them by medications use and number of diagnoses, and found diagnoses categories with above average readmission rates.
- **Findings**: Summarized the results into four key findings that connect back to the main business problem.

##  Key SQL Techniques Used

- CTEs to stage a clean, reusable risk cohort across multiple queries
- Window functions: RANK() OVER(PARTITION BY) to rank medication burden within age groups, NTILE(4) to build risk quartiles 
- CASE-based tiering to convert variables into business-readale risk categories
- Correlated subqueries with HAVING to isolate diagnosis categories performing above population-wide average
- Multi-table joins against ID-mapping reference tables to convert numeric codes into readable lables

## Findings 

1. Circulatory, injury, and diabetes had the highest readmission rates among all diagnosis categories, and also had exceeded the average readmission rate.
2. Patients with more prior inpatient visits in the prior year showed a substantially risk, supporting prior utilization as a strong predictive sign.
3. discharge disposition mattered significantly, patients discharged to certain facility types showed measurable different readmission rate than those discharged home.
4. Findings around medication changes at discharge and A1C testing during the stay align with the original clinical research question this dataset was collected to investigate.

## Recommendations
- Focus discharge planning and follow-up on patients with the highest risk based on past hospital visits.
- Give extra care coordination to patients with heart/circulatory conditions, injury and diabetes, due to that they have higher readmission rates.
- Review discharge process at facilities with high readmission rates to find areas that could be improved.

  
   
