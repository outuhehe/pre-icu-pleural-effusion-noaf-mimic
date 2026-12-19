-- 142a_create_report_flags.sql
-- Empty staging table for sentence-level exposure flags loaded from CSV.
-- ASCII only.

DROP TABLE IF EXISTS work_cxr.ct_report_flags;
CREATE TABLE work_cxr.ct_report_flags (
  stay_id integer PRIMARY KEY,
  note_id text,
  pos_sentence_n integer,
  neg_sentence_n integer,
  auto_pos integer,
  final_pos integer,
  final_uncertain integer,
  final_size text,
  final_laterality text,
  review_status text,
  any_resolution_wording integer,
  mixed_polarity integer,
  effusion_sentences text
);