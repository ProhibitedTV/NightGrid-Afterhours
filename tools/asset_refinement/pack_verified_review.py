"""Publish a per-run portable review archive only after strict catalog coverage."""
import argparse
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from refine import sha
from sealed_batch_audit import sealed_jobs
from review_packet import export, DEFAULT_LIMIT
from verify_review_packet import verify, unique_pairs

def coverage(raw,refined):
    _,jobs=sealed_jobs(raw)
    props={j["key"] for j in jobs if j["kind"]=="prop"}
    expected={j["key"] for j in jobs}
    if not props:
        raise ValueError("No prop review expected")
    path=refined/"review-1024.json"
    with path.open("rb") as f:
        report=json.loads(f.read(),object_pairs_hook=unique_pairs)
    if (report.get("schema")!=1 or report.get("status")!="unapproved"
            or report.get("bake_size")!=1024):
        raise ValueError("Unexpected refinement review schema")
    rows={}
    for row in report["rows"]:
        key=row["candidate"]
        if key in rows:
            raise ValueError("Duplicate review candidate")
        rows[key]=row
    if set(rows)!=expected:
        raise ValueError("Review catalog coverage mismatch")
    if any(rows[key]["status"]!="review-required" or not rows[key].get("versions") for key in props):
        raise ValueError("Missing reviewed prop; resolve or quarantine separately")
    if any(rows[key]["status"]!="no-complete-mesh" or rows[key].get("versions") for key in expected-props):
        raise ValueError("Unexpected material mesh review status")
    return len(props),sum(len(rows[key]["versions"]) for key in props)

def pack(raw,refined,previews,output,limit=DEFAULT_LIMIT):
    props,versions=coverage(raw,refined)
    # Build and verify in a private temporary directory beside the final output.
    # Publish exclusively so even an accidental repeated run preserves history.
    with TemporaryDirectory(prefix=".review-",dir=output.parent) as tmp:
        stage=Path(tmp)/"review.zip"
        export(refined,previews,1024,stage,limit)
        report=verify(stage,limit)
        if report["versions"]!=versions:
            raise ValueError("Packet version coverage mismatch")
        digest=sha(stage)
        with output.open("xb") as dst:
            try:
                with stage.open("rb") as src:
                    for block in iter(lambda:src.read(1024*1024),b""):
                        dst.write(block)
                dst.flush()
            except BaseException:
                dst.close()
                output.unlink(missing_ok=True)
                raise
        if sha(output)!=digest:
            raise ValueError("Published packet hash mismatch; preserve for investigation")
    return dict(report,archive_sha256=digest,prop_candidates=props,
                scope="complete prop review coverage only; material and native visual acceptance separate")

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for name in ("raw","refined","previews","output"):
        p.add_argument("--"+name,type=Path,required=True)
    a=p.parse_args()
    print(json.dumps(pack(a.raw,a.refined,a.previews,a.output),indent=2))

if __name__=="__main__":
    main()
