-- ICU support flags used by the NOAF CT analysis
-- Creates work_cxr.vent_flag and work_cxr.vaso_flag
-- Rules: materialize, unique indexes, no real-year filter on intime, one row per stay

-- 1) Invasive mechanical ventilation flags (first 24 h and any time during ICU stay)
DROP TABLE IF EXISTS work_cxr.vent_flag;
CREATE TABLE work_cxr.vent_flag AS
SELECT v.stay_id,
       max(CASE WHEN v.ventilation_status = 'InvasiveVent'
                 AND v.starttime <= c.intime + interval '24 hours'
                 AND coalesce(v.endtime, c.outtime) > c.intime
                THEN 1 ELSE 0 END) AS inv_vent_24h,
       max(CASE WHEN v.ventilation_status = 'InvasiveVent' THEN 1 ELSE 0 END) AS inv_vent_stay
FROM mimiciv_derived.ventilation v
JOIN work_cxr.cohort_base c ON c.stay_id = v.stay_id
GROUP BY v.stay_id;

CREATE UNIQUE INDEX vent_flag_stay_idx ON work_cxr.vent_flag (stay_id);

-- 2) Vasoactive agent flags (first 24 h and any time during ICU stay)
DROP TABLE IF EXISTS work_cxr.vaso_flag;
CREATE TABLE work_cxr.vaso_flag AS
SELECT va.stay_id,
       max(CASE WHEN (coalesce(va.norepinephrine,0) > 0 OR coalesce(va.epinephrine,0) > 0
                  OR coalesce(va.dopamine,0) > 0 OR coalesce(va.phenylephrine,0) > 0
                  OR coalesce(va.vasopressin,0) > 0 OR coalesce(va.dobutamine,0) > 0
                  OR coalesce(va.milrinone,0) > 0)
                 AND va.starttime <= c.intime + interval '24 hours'
                 AND coalesce(va.endtime, c.outtime) > c.intime
                THEN 1 ELSE 0 END) AS vaso_24h,
       max(CASE WHEN coalesce(va.norepinephrine,0) > 0 THEN 1 ELSE 0 END) AS norepi_stay
FROM mimiciv_derived.vasoactive_agent va
JOIN work_cxr.cohort_base c ON c.stay_id = va.stay_id
GROUP BY va.stay_id;

CREATE UNIQUE INDEX vaso_flag_stay_idx ON work_cxr.vaso_flag (stay_id);