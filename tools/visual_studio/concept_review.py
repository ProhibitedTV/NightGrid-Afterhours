"""Opt-in, hash-bound human concept acceptance before expensive reconstruction."""
import argparse
import json
from pathlib import Path
from batch import digest, verified, write_json

def approved(folder, job):
    try:
        concept = folder / "concept.png"
        review = json.loads((folder / "concept-review.json").read_text(encoding="utf-8"))
        return (verified(concept, folder/"image.json", job)
                and review["key"] == job["key"]
                and review["concept_sha256"] == digest(concept)
                and review["decision"] == "approved-single-object"
                and isinstance(review["reviewer"], str)
                and bool(review["reviewer"].strip()))
    except (OSError, ValueError, KeyError, TypeError):
        return False

def approve(folder, expected_sha, reviewer):
    if not reviewer.strip():
        raise ValueError("Reviewer required")
    meta = json.loads((folder/"image.json").read_text(encoding="utf-8"))
    job = meta["job"]
    concept = folder/"concept.png"
    if job.get("require_concept_review") is not True or folder.name != job["key"]:
        raise ValueError("Not a review-gated candidate")
    if not verified(concept, folder/"image.json",job) or digest(concept) != expected_sha:
        raise ValueError("Concept changed or does not match reviewed hash")
    write_json(folder/"concept-review.json",{"key":job["key"],"concept_sha256":expected_sha,
               "reviewer":reviewer.strip(),"decision":"approved-single-object"})

def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("candidate",type=Path)
    p.add_argument("--sha256",required=True)
    p.add_argument("--reviewer",required=True)
    p.add_argument("--confirm-single-object",action="store_true",required=True)
    a=p.parse_args()
    approve(a.candidate,a.sha256,a.reviewer)
    print("Approved exact concept for reconstruction only; mesh remains unapproved.")

if __name__ == "__main__":
    main()
