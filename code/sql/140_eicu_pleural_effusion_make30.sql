-- 140_eicu_pleural_effusion_make30.sql
-- External consistency analysis in eICU-CRD using ICD/clinical diagnosis of pleural effusion.
-- Exposure is diagnosis-based, not chest radiograph. ASCII only.


CREATE SCHEMA IF NOT EXISTS work_cxr_eicu;

DROP TABLE IF EXISTS work_cxr_eicu.eicu_pe_base;
CREATE TABLE work_cxr_eicu.eicu_pe_base AS
WITH pat AS (
  SELECT p.patientunitstayid,
         p.hospitalid,
         p.patienthealthsystemstayid,
         p.gender,
         CASE
           WHEN regexp_matches(CAST(p.age AS VARCHAR), '^[0-9]+$') THEN TRY_CAST(p.age AS INTEGER)
           WHEN p.age LIKE '>%' THEN 90
           ELSE NULL
         END AS age,
         p.ethnicity,
         p.apacheadmissiondx,
         p.unittype,
         p.unitvisitnumber,
         p.hospitaldischargestatus,
         p.hospitaldischargeoffset,
         p.unitdischargestatus,
         p.unitdischargeoffset
  FROM eicu_crd.patient p
  WHERE p.unitvisitnumber = 1
    AND p.gender IS NOT NULL
    AND (
      (regexp_matches(CAST(p.age AS VARCHAR), '^[0-9]+$') AND TRY_CAST(p.age AS INTEGER) >= 18)
      OR p.age LIKE '>%'
    )
),
ap AS (
  SELECT patientunitstayid,
         max(CASE WHEN apacheversion = 'IV' THEN apachescore ELSE NULL END) AS apachescore,
         max(CASE WHEN apacheversion = 'IV' THEN acutephysiologyscore ELSE NULL END) AS aps
  FROM eicu_crd.apachepatientresult
  GROUP BY patientunitstayid
),
pv AS (
  SELECT patientunitstayid,
         max(CASE WHEN aids = 1 THEN 1 ELSE 0 END) AS aids,
         max(CASE WHEN hepaticfailure = 1 THEN 1 ELSE 0 END) AS hepaticfailure,
         max(CASE WHEN lymphoma = 1 THEN 1 ELSE 0 END) AS lymphoma,
         max(CASE WHEN metastaticcancer = 1 THEN 1 ELSE 0 END) AS metastaticcancer,
         max(CASE WHEN leukemia = 1 THEN 1 ELSE 0 END) AS leukemia,
         max(CASE WHEN immunosuppression = 1 THEN 1 ELSE 0 END) AS immunosuppression,
         max(CASE WHEN cirrhosis = 1 THEN 1 ELSE 0 END) AS cirrhosis_apache
  FROM eicu_crd.apachepredvar
  GROUP BY patientunitstayid
),
ph AS (
  SELECT patientunitstayid,
         max(CASE WHEN regexp_matches(lower(coalesce(pasthistorypath,'')||' '||coalesce(pasthistoryvalue,'')||' '||coalesce(pasthistoryvaluetext,'')), '(congestive heart failure|chf)') THEN 1 ELSE 0 END) AS chf,
         max(CASE WHEN regexp_matches(lower(coalesce(pasthistorypath,'')||' '||coalesce(pasthistoryvalue,'')||' '||coalesce(pasthistoryvaluetext,'')), 'copd') THEN 1 ELSE 0 END) AS copd,
         max(CASE WHEN regexp_matches(lower(coalesce(pasthistorypath,'')||' '||coalesce(pasthistoryvalue,'')||' '||coalesce(pasthistoryvaluetext,'')), 'cirrhosis') THEN 1 ELSE 0 END) AS cirrhosis_hx,
         max(CASE WHEN regexp_matches(lower(coalesce(pasthistorypath,'')||' '||coalesce(pasthistoryvalue,'')||' '||coalesce(pasthistoryvaluetext,'')), '(hemodialysis|peritoneal dialysis)') THEN 1 ELSE 0 END) AS dialysis_hx,
         max(CASE WHEN regexp_matches(lower(coalesce(pasthistorypath,'')||' '||coalesce(pasthistoryvalue,'')||' '||coalesce(pasthistoryvaluetext,'')), '(malignan|metastatic|lymphoma|leukemia|myeloma)') THEN 1 ELSE 0 END) AS malignancy_hx,
         max(CASE WHEN regexp_matches(lower(coalesce(pasthistorypath,'')||' '||coalesce(pasthistoryvalue,'')||' '||coalesce(pasthistoryvaluetext,'')), '(renal insufficiency|renal failure|chronic kidney|ckd)') THEN 1 ELSE 0 END) AS ckd_hx
  FROM eicu_crd.pasthistory
  WHERE pasthistoryoffset <= 0
  GROUP BY patientunitstayid
),
dx AS (
  SELECT d.patientunitstayid,
         max(CASE WHEN d.diagnosisstring ILIKE 'pulmonary|pleural disorders|pleural effusion%'
                   AND d.diagnosisoffset BETWEEN 0 AND 1440
                   AND d.diagnosisoffset <= p.unitdischargeoffset
                   AND d.diagnosisstring NOT ILIKE '%suspected%' THEN 1 ELSE 0 END) AS pe_dx_24h,
         max(CASE WHEN d.diagnosisstring ILIKE 'pulmonary|pleural disorders|pleural effusion%' THEN 1 ELSE 0 END) AS pe_dx_any,
         max(CASE WHEN diagnosisstring ILIKE '%ESRD%'
                   OR diagnosisstring ILIKE '%Stage 5 (GFR <14)%'
                   OR diagnosisstring ILIKE '%chronic kidney disease|Stage 5%' THEN 1 ELSE 0 END) AS esrd_dx,
         max(CASE WHEN diagnosisstring ILIKE '%malignan%'
                   OR diagnosisstring ILIKE '%metastatic%'
                   OR diagnosisstring ILIKE '%lymphoma%'
                   OR diagnosisstring ILIKE '%leukemia%'
                   OR diagnosisstring ILIKE '%myeloma%' THEN 1 ELSE 0 END) AS malignancy_dx
  FROM eicu_crd.diagnosis d
  JOIN eicu_crd.patient p ON p.patientunitstayid = d.patientunitstayid
  GROUP BY d.patientunitstayid
),
rrt AS (
  SELECT patientunitstayid,
         max(CASE WHEN regexp_matches(treatmentstring, '(dialysis|C V V H|CVVH|SLED)', 'i')
                   AND treatmentstring NOT ILIKE '%insertion%'
                   AND treatmentstring NOT ILIKE '%access surgery%'
                   AND treatmentstring NOT ILIKE '%shunt%'
                   AND treatmentstring NOT ILIKE '%drug removal%'
                   AND treatmentstring NOT ILIKE '%chronic renal failure%'
                   AND treatmentoffset BETWEEN 0 AND 43200
                  THEN 1 ELSE 0 END) AS rrt_new
  FROM eicu_crd.treatment
  GROUP BY patientunitstayid
),
cr_first AS (
  SELECT DISTINCT ON (patientunitstayid)
         patientunitstayid,
         labresult AS scr_baseline,
         labresultoffset AS scr_baseline_offset
  FROM eicu_crd.lab
  WHERE labname = 'creatinine'
    AND labresult BETWEEN 0.1 AND 20
    AND labresultoffset BETWEEN -1440 AND 1440
  ORDER BY patientunitstayid, labresultoffset ASC, labid ASC
),
cr_last AS (
  SELECT DISTINCT ON (patientunitstayid)
         patientunitstayid,
         labresult AS scr_last,
         labresultoffset AS scr_last_offset
  FROM eicu_crd.lab
  WHERE labname = 'creatinine'
    AND labresult BETWEEN 0.1 AND 20
    AND labresultoffset BETWEEN 0 AND 43200
  ORDER BY patientunitstayid, labresultoffset DESC, labid DESC
)
SELECT p.patientunitstayid,
       p.hospitalid,
       p.gender,
       p.age,
       p.ethnicity,
       p.apacheadmissiondx,
       p.unittype,
       p.hospitaldischargestatus,
       p.hospitaldischargeoffset,
       p.unitdischargestatus,
       p.unitdischargeoffset,
       coalesce(a.apachescore, NULL) AS apachescore,
       coalesce(a.aps, NULL) AS aps,
       coalesce(pv.aids, 0) AS aids,
       coalesce(pv.hepaticfailure, 0) AS hepaticfailure,
       coalesce(pv.lymphoma, 0) AS lymphoma,
       coalesce(pv.metastaticcancer, 0) AS metastaticcancer,
       coalesce(pv.leukemia, 0) AS leukemia,
       coalesce(pv.immunosuppression, 0) AS immunosuppression,
       coalesce(pv.cirrhosis_apache, 0) AS cirrhosis_apache,
       coalesce(ph.chf, 0) AS chf,
       coalesce(ph.copd, 0) AS copd,
       coalesce(ph.cirrhosis_hx, 0) AS cirrhosis_hx,
       coalesce(ph.dialysis_hx, 0) AS dialysis_hx,
       coalesce(ph.malignancy_hx, 0) AS malignancy_hx,
       coalesce(dx.pe_dx_24h, 0) AS pe_dx_24h,
       coalesce(dx.pe_dx_any, 0) AS pe_dx_any,
       coalesce(dx.esrd_dx, 0) AS esrd_dx,
       coalesce(ph.ckd_hx, 0) AS ckd_hx,
       coalesce(dx.malignancy_dx, 0) AS malignancy_dx,
       coalesce(rrt.rrt_new, 0) AS rrt_new,
       cf.scr_baseline,
       cf.scr_baseline_offset,
       cl.scr_last,
       cl.scr_last_offset,
       CASE WHEN p.hospitaldischargestatus = 'Expired'
             AND p.hospitaldischargeoffset BETWEEN 0 AND 43200
            THEN 1 ELSE 0 END AS death_30d
FROM pat p
LEFT JOIN ap a ON a.patientunitstayid = p.patientunitstayid
LEFT JOIN pv ON pv.patientunitstayid = p.patientunitstayid
LEFT JOIN ph ON ph.patientunitstayid = p.patientunitstayid
LEFT JOIN dx ON dx.patientunitstayid = p.patientunitstayid
LEFT JOIN rrt ON rrt.patientunitstayid = p.patientunitstayid
LEFT JOIN cr_first cf ON cf.patientunitstayid = p.patientunitstayid
LEFT JOIN cr_last cl ON cl.patientunitstayid = p.patientunitstayid;
CREATE UNIQUE INDEX eicu_pe_base_pid_idx ON work_cxr_eicu.eicu_pe_base (patientunitstayid);

SELECT count(*) AS n,
       count(DISTINCT patientunitstayid) AS n_stay,
       count(*) FILTER (WHERE pe_dx_24h = 1) AS pe_dx_24h,
       count(*) FILTER (WHERE pe_dx_any = 1) AS pe_dx_any,
       count(*) FILTER (WHERE esrd_dx = 1 OR dialysis_hx = 1) AS esrd_or_dialysis,
       count(*) FILTER (WHERE death_30d = 1) AS death_30d,
       count(*) FILTER (WHERE rrt_new = 1) AS rrt_new,
       count(*) FILTER (WHERE scr_baseline IS NOT NULL) AS has_baseline,
       count(*) FILTER (WHERE scr_last IS NOT NULL) AS has_last
FROM work_cxr_eicu.eicu_pe_base;

SELECT count(*) AS n,
       count(*) FILTER (WHERE death_30d = 1) AS death_30d,
       count(*) FILTER (WHERE rrt_new = 1) AS rrt_new,
       count(*) FILTER (WHERE scr_baseline IS NOT NULL AND scr_last IS NOT NULL
                          AND scr_last >= 2 * scr_baseline) AS prd,
       count(*) FILTER (WHERE death_30d = 1 OR rrt_new = 1
                          OR (scr_baseline IS NOT NULL AND scr_last IS NOT NULL
                              AND scr_last >= 2 * scr_baseline)) AS make30
FROM work_cxr_eicu.eicu_pe_base
WHERE esrd_dx = 0 AND dialysis_hx = 0;
