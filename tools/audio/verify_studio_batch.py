"""Read-only audit of the exact neon-grunge studio batch; no model loading."""
import argparse
import json
from pathlib import Path
import re
from nightgrid_music_batch import CUES, PROFILES, cue_palette, digest, sha, audio_info

HEX = re.compile(r"[a-f0-9]{64}")
PROFILE = dict(PROFILES["studio"], name="studio")

def read_json(folder, name):
    path=folder/name
    if path.is_symlink() or not path.is_file() or path.stat().st_size>16*1024**2:
        raise ValueError("Missing, unsafe or oversized metadata: "+name)
    return json.loads(path.read_text(encoding="utf-8"))

def expected_jobs():
    jobs={}
    for i,(cue,scene,duration,bpm,key,direction) in enumerate(cue_palette("neon-grunge-v1")):
        for take in (1,2):
            ident=f"{cue}.take-{take:02}"
            jobs[ident]=dict(id=ident,scene=scene,duration=duration,bpm=bpm,key=key,
                direction=direction+" Original instrumental only; no vocals, no borrowed melodies.",
                seed=271100+i*100+take)
    return jobs

def verify(folder):
    if folder.is_symlink() or not folder.is_dir():
        raise ValueError("Unsafe or missing batch directory")
    checkpoint=read_json(folder,"checkpoint.json")
    if (checkpoint.get("generation_profile")!=PROFILE or checkpoint.get("dit")!=PROFILE["dit"]
            or checkpoint.get("lm")!=PROFILE["lm"]
            or not re.fullmatch(r"[a-f0-9]{40}",str(checkpoint.get("source_commit","")))):
        raise ValueError("Checkpoint does not match exact studio profile")
    weights=checkpoint.get("files_sha256")
    if not isinstance(weights,dict) or not weights or not all(
            isinstance(k,str) and isinstance(v,str) and HEX.fullmatch(v) for k,v in weights.items()):
        raise ValueError("Invalid checkpoint fingerprint inventory")
    for model in (PROFILE["dit"],PROFILE["lm"],"vae","Qwen3-Embedding-0.6B"):
        if not any(k.startswith(model+"/") and k.endswith(".safetensors") for k in weights):
            raise ValueError("Checkpoint inventory missing weights for "+model)
    checkpoint_hash=digest(checkpoint)
    manifest=read_json(folder,"manifest.json")
    jobs=expected_jobs()
    rows=manifest.get("candidates")
    if manifest.get("schema")!=1 or not isinstance(rows,list) or len(rows)!=len(jobs):
        raise ValueError("Incomplete studio manifest")
    by_id={}
    for row in rows:
        ident=row.get("id")
        if ident not in jobs or ident in by_id:
            raise ValueError("Unknown or duplicate cue take")
        by_id[ident]=row
    total_seconds=0
    for ident,job in jobs.items():
        row=by_id[ident]
        name=ident+".wav"
        if row.get("file")!=name or read_json(folder,ident+".json")!=row:
            raise ValueError("Manifest/sidecar mismatch: "+ident)
        spec={"job":job,"checkpoint":checkpoint_hash,"steps":PROFILE["steps"],
              "shift":3.0,"thinking":True,"instrumental":True,"batch_size":1,
              "encoding":"pcm_s24le/48000/stereo","generation_profile":PROFILE,
              "source_format":"wav32"}
        if (row.get("fingerprint")!=digest(spec) or row.get("generation_profile")!=PROFILE
                or row.get("source_format")!="wav32" or row.get("model")!="ace-step"
                or row.get("checkpoint")!=f'{PROFILE["dit"]}+{PROFILE["lm"]}; sha256:{checkpoint_hash}'
                or row.get("requested_seed")!=job["seed"] or row.get("requested_duration")!=job["duration"]
                or row.get("scene")!=job["scene"] or row.get("direction")!=job["direction"]):
            raise ValueError("Cue specification mismatch: "+ident)
        wav=folder/name
        if wav.is_symlink() or not wav.is_file() or sha(wav)!=row.get("sha256"):
            raise ValueError("WAV hash mismatch: "+ident)
        info=audio_info(wav)
        if (info!=row.get("audio") or info["sample_rate"]!=48000 or info["channels"]!=2
                or info["bit_depth"]!=24
                or abs(info["seconds"]-job["duration"])>max(4,job["duration"]*.12)):
            raise ValueError("WAV format or duration mismatch: "+ident)
        total_seconds+=info["seconds"]
    return {"status":"integrity-verified","scope":"current cue contract and recorded provenance only; not listening, rights or installed-weight verification",
            "takes":len(jobs),"cues":len(CUES),"seconds":round(total_seconds,3),
            "checkpoint_sha256":checkpoint_hash,"manifest_sha256":sha(folder/"manifest.json")}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("batch",type=Path)
    a=p.parse_args()
    print(json.dumps(verify(a.batch),indent=2))

if __name__=="__main__":
    main()
