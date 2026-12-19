# 142_parse_ct_reports_v2.py
# Sentence-level pleural effusion parser for pre-ICU chest CT reports.
# ASCII only. Reads cxr_142_reports_body.csv and writes:
#   out/cxr_142_report_flags_v2.csv
#   out/cxr_142_review_candidates.csv (all reports needing manual adjudication)
# Manual decisions are read from out/cxr_142_manual_overrides.csv if present.

import csv
import os
import re

PROJ = os.environ.get("MIMIC_PROJ", os.getcwd())
OUT = os.path.join(PROJ, "out")
SRC = os.path.join(OUT, "cxr_142_reports_body.csv")
DST = os.path.join(OUT, "cxr_142_report_flags_v2.csv")
CAND = os.path.join(OUT, "cxr_142_review_candidates.csv")
OVR = os.path.join(OUT, "cxr_142_manual_overrides.csv")
if not os.path.exists(OVR):
    OVR = os.path.join(PROJ, "docs", "cxr_142_manual_overrides.csv")

NEG_BEFORE = re.compile(
    r"(^|[^a-z])(no|without|negative\s+for|absence\s+of|neither|free\s+of|"
    r"resolution\s+of|resolved)([^a-z]|$)", re.I)
NEG_AFTER = re.compile(
    r"^[^.]{0,45}?\b(is|are|was|were|has|have)?\s*"
    r"(not\s+(seen|identified|present|evident|visualized)|absent|none|"
    r"has\s+resolved|have\s+resolved|is\s+resolved|are\s+resolved|resolved)\b", re.I)
HEDGE = re.compile(
    r"(possible|probable|questionable|suspicious\s+for|cannot\s+(be\s+)?exclud|"
    r"not\s+(entirely\s+)?excluded|may\s+represent|may\s+be\s+a|"
    r"there\s+may\s+be|likely\s+(a\s+)?(trace|small|moderate|large)?\s*pleural)", re.I)
MENTION = re.compile(r"pleural\s+effusions?", re.I)
LARGE = re.compile(r"\b(large|massive)\b", re.I)
MOD = re.compile(r"\bmoderate\b", re.I)
SMALL = re.compile(r"\b(small|mild|trace|tiny|minimal|trivial)\b", re.I)
BILAT = re.compile(r"\bbilateral\b|\bbibasilar\b", re.I)
LEFT = re.compile(r"\bleft\b", re.I)
RIGHT = re.compile(r"\bright\b", re.I)


def split_sentences(text):
    text = re.sub(r"\s+", " ", text or "").strip()
    # Split at sentence end followed by a capital letter or a section label.
    parts = re.split(r"(?<=[.!?])\s+(?=[A-Z])", text)
    out = []
    for p in parts:
        # Further split before all-caps section labels.
        out.extend(re.split(r"\s+(?=[A-Z][A-Z /]{3,}:)", p))
    return [s.strip() for s in out if s.strip()]


CLAUSE_SPLIT = re.compile(
    r"(?:,\s*(?:but|although|however|yet|while|whereas)\b|;\s*)", re.I)
STABLE = re.compile(
    r"\b(no\s+change|unchanged|stable|similar|stable\s+in\s+size|"
    r"no\s+significant\s+change)\b", re.I)


def classify_sentence(s):
    flags = []
    for m in MENTION.finditer(s):
        a = max(0, m.start() - 90)
        b = min(len(s), m.end() + 70)
        before = s[a:m.start()]
        after = s[m.end():b]
        # Limit negation scope to the clause containing this mention.
        cuts = list(CLAUSE_SPLIT.finditer(before))
        if cuts:
            before_clause = before[cuts[-1].end():]
        else:
            before_clause = before
        cuts_after = list(CLAUSE_SPLIT.finditer(after))
        after_clause = after[:cuts_after[0].start()] if cuts_after else after
        stable = bool(STABLE.search(before_clause))
        neg = False
        for nm in NEG_BEFORE.finditer(before_clause):
            seg = before_clause[nm.end():]
            if len(seg) <= 70:
                neg = True
        if NEG_AFTER.search(after_clause):
            neg = True
        # "No X or Y" where effusion follows the negation.
        if re.search(r"\b(no|without)\b[^.;]{0,60}$", before_clause, re.I):
            neg = True
        # Follow-up stability wording (no change/stable) describes a present effusion.
        if stable and not NEG_AFTER.search(after_clause):
            neg = False
        if not neg:
            flags.append("pos")
        else:
            flags.append("neg")
    return flags


def main():
    rows = list(csv.DictReader(open(SRC, encoding="utf-8")))
    overrides = {}
    if os.path.exists(OVR):
        for r in csv.DictReader(open(OVR, encoding="utf-8")):
            overrides[str(r["stay_id"]).strip()] = r

    out_rows = []
    cand_rows = []
    for r in rows:
        body = r.get("body", "") or ""
        sents = split_sentences(body)
        eff_sents = [s for s in sents if MENTION.search(s)]
        labels = []
        for s in eff_sents:
            labels.extend(classify_sentence(s))
        n_pos = sum(1 for x in labels if x == "pos")
        n_neg = sum(1 for x in labels if x == "neg")
        pos_sents = []
        for s in eff_sents:
            if "pos" in classify_sentence(s):
                pos_sents.append(s)
        auto_pos = 1 if n_pos > 0 else 0
        # Old body-level rule for comparison is joined later; flag ambiguity here.
        resolution = any(re.search(r"\b(resolved|resolution)\b", s, re.I) for s in eff_sents)
        mixed = (n_pos > 0 and n_neg > 0)
        hedge = any(HEDGE.search(s) for s in pos_sents)
        uncertain = 1 if auto_pos == 1 and hedge else 0
        if auto_pos == 0:
            size = "none"
            lat = "none"
        else:
            size = "unknown"
            if any(LARGE.search(s) for s in pos_sents):
                size = "large"
            elif any(MOD.search(s) for s in pos_sents):
                size = "moderate"
            elif any(SMALL.search(s) for s in pos_sents):
                size = "small"
            lat = "unknown"
            if any(BILAT.search(s) for s in pos_sents):
                lat = "bilateral"
            else:
                has_l = any(LEFT.search(s) for s in pos_sents)
                has_r = any(RIGHT.search(s) for s in pos_sents)
                if has_l and has_r:
                    lat = "bilateral"
                elif has_l:
                    lat = "left"
                elif has_r:
                    lat = "right"
        pos_final = auto_pos
        size_final = size
        lat_final = lat
        uncertain_final = uncertain
        review = "auto"
        if str(r["stay_id"]) in overrides:
            o = overrides[str(r["stay_id"])]
            pos_final = int(o["final_pos"])
            size_final = o["final_size"]
            lat_final = o["final_laterality"]
            uncertain_final = int(o["final_uncertain"])
            review = "manual"
        out_rows.append({
            "stay_id": r["stay_id"], "note_id": r["note_id"],
            "pos_sentence_n": n_pos, "neg_sentence_n": n_neg,
            "auto_pos": auto_pos, "final_pos": pos_final,
            "final_uncertain": uncertain_final,
            "final_size": size_final, "final_laterality": lat_final,
            "review_status": review,
            "any_resolution_wording": int(resolution),
            "mixed_polarity": int(mixed),
            "effusion_sentences": " || ".join(eff_sents)[:1600],
        })
        if resolution or mixed or (auto_pos == 0 and n_pos > 0):
            cand_rows.append(out_rows[-1])
    cols = ["stay_id", "note_id", "pos_sentence_n", "neg_sentence_n", "auto_pos",
            "final_pos", "final_uncertain", "final_size", "final_laterality",
            "review_status", "any_resolution_wording", "mixed_polarity",
            "effusion_sentences"]
    with open(DST, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        for x in out_rows:
            w.writerow(x)
    with open(CAND, "w", encoding="utf-8", newline="") as f:
        w = csv.DictWriter(f, fieldnames=cols)
        w.writeheader()
        for x in cand_rows:
            w.writerow(x)
    print("reports", len(out_rows), "auto_pos", sum(x["final_pos"] for x in out_rows),
          "candidates", len(cand_rows))


if __name__ == "__main__":
    main()