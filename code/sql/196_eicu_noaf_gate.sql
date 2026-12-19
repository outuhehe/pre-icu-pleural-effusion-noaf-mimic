-- 196_eicu_noaf_gate.sql
-- eICU NOAF direction-validation analytic table (diagnosis-based pleural effusion).
-- ASCII only.


DROP TABLE IF EXISTS work_cxr_eicu.noaf_gate;
CREATE TABLE work_cxr_eicu.noaf_gate AS
WITH base AS (
  SELECT b.*,
         CASE WHEN b.pe_dx_24h = 1 THEN 1
              WHEN b.pe_dx_any = 0 THEN 0
              ELSE NULL END AS exp_group
  FROM work_cxr_eicu.eicu_pe_base b
),
hx AS (
  SELECT patientunitstayid,
         max(CASE WHEN pasthistorypath ILIKE '%atrial fibrillation%' THEN 1 ELSE 0 END) AS hx_af
  FROM eicu_crd.pasthistory
  WHERE pasthistoryoffset <= 0
  GROUP BY patientunitstayid
),
dx AS (
  SELECT d.patientunitstayid,
         max(CASE WHEN (d.diagnosisstring ILIKE '%atrial fibrillation%' OR d.diagnosisstring ILIKE '%atrial flutter%')
                   AND d.diagnosisoffset > 0
                   AND d.diagnosisoffset <= p.unitdischargeoffset THEN 1 ELSE 0 END) AS dx_af_after,
         max(CASE WHEN (d.diagnosisstring ILIKE '%atrial fibrillation%' OR d.diagnosisstring ILIKE '%atrial flutter%')
                   AND d.diagnosisoffset <= 0 THEN 1 ELSE 0 END) AS dx_af_before
  FROM eicu_crd.diagnosis d
  JOIN eicu_crd.patient p ON p.patientunitstayid = d.patientunitstayid
  GROUP BY d.patientunitstayid
)
SELECT b.patientunitstayid,
       b.hospitalid,
       b.exp_group,
       coalesce(d.dx_af_after, 0) AS noaf,
       b.age,
       CASE WHEN upper(b.gender) = 'FEMALE' THEN 1 ELSE 0 END AS female,
       CASE WHEN b.ethnicity = 'Caucasian' THEN 'White'
            WHEN b.ethnicity = 'African American' THEN 'Black'
            WHEN b.ethnicity = 'Hispanic' THEN 'Hispanic'
            ELSE 'Other' END AS race4,
       coalesce(b.chf, 0) AS chf,
       coalesce(b.copd, 0) AS copd,
       coalesce(b.ckd_hx, 0) AS ckd,
       coalesce(b.cirrhosis_hx, 0) AS cirrhosis,
       coalesce(b.malignancy_hx, 0) AS malignancy,
       coalesce(b.immunosuppression, 0) AS immunosupp,
       b.apachescore,
       b.scr_baseline,
       b.unittype
FROM base b
LEFT JOIN hx h ON h.patientunitstayid = b.patientunitstayid
LEFT JOIN dx d ON d.patientunitstayid = b.patientunitstayid
WHERE b.exp_group IS NOT NULL
  AND coalesce(h.hx_af, 0) = 0
  AND coalesce(d.dx_af_before, 0) = 0;

CREATE UNIQUE INDEX noaf_gate_eicu_pid_idx ON work_cxr_eicu.noaf_gate (patientunitstayid);

SELECT exp_group,
       count(*) AS n,
       sum(noaf::int) AS events,
       round(100.0 * sum(noaf::int) / count(*), 2) AS pct
FROM work_cxr_eicu.noaf_gate
GROUP BY exp_group
ORDER BY exp_group;

SELECT count(*) AS n,
       count(age) AS age_n,
       count(apachescore) AS apache_n,
       count(scr_baseline) AS scr_n
FROM work_cxr_eicu.noaf_gate;
