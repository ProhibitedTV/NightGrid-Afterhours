"""Read-only SDXL prompt audit; CPU tokenization, local pinned cache only."""
import argparse
import json
from pathlib import Path
import re
from prompts import positive, NEGATIVE
from batch import HOME, jobs
MODEL="stabilityai/stable-diffusion-xl-base-1.0"

def inspect_text(tokenizer,text):
    # Count special tokens too, just as the diffusion pipeline does.
    ids=tokenizer(text,add_special_tokens=True,truncation=False,verbose=False)["input_ids"]
    limit=tokenizer.model_max_length
    if type(limit) is not int or not 2<=limit<=1024:
        raise ValueError("Unexpected tokenizer context length")
    # The truncating call includes EOS in the last position. Derive the
    # omitted content from the untruncated IDs, excluding original EOS.
    omitted=ids[limit-1:-1] if len(ids)>limit else []
    return {"tokens":len(ids),"limit":limit,"truncated":len(ids)>limit,
            "omitted_text":tokenizer.decode(omitted,skip_special_tokens=True) if omitted else ""}

def report(rows,tokenizers):
    by_asset={}
    negative={name:inspect_text(tok,NEGATIVE) for name,tok in tokenizers.items()}
    for job in rows:
        key=job["id"]
        if key in by_asset:
            continue
        text=positive(job)
        checks={name:inspect_text(tok,text) for name,tok in tokenizers.items()}
        by_asset[key]={"asset":key,"kind":job["kind"],"prompt":text,"encoders":checks}
    return {"scope":"prompt coverage only; no inference, no asset or ledger changes",
            "subjects":len(by_asset),"truncated_subjects":sum(any(x["truncated"] for x in r["encoders"].values()) for r in by_asset.values()),
            "negative":negative,"rows":list(by_asset.values())}

def load_tokenizers(factory_home,revision,loader):
    cache=factory_home/"hf/hub"
    return {name:loader(MODEL,subfolder=name,revision=revision,
                        cache_dir=str(cache),local_files_only=True)
            for name in ("tokenizer","tokenizer_2")}

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--factory-home",type=Path,default=HOME)
    a=p.parse_args()
    path=a.factory_home/(MODEL.replace("/","--")+".revision")
    revision=path.read_text().strip()
    if not re.fullmatch(r"[a-f0-9]{40}",revision):
        raise ValueError("Invalid pinned model revision")
    # Import only the tokenizer; never load the diffusion pipeline or weights.
    from transformers import CLIPTokenizer
    tokenizers=load_tokenizers(a.factory_home,revision,CLIPTokenizer.from_pretrained)
    result=report(jobs(),tokenizers)
    result["model"]=MODEL
    result["revision"]=revision
    print(json.dumps(result,indent=2))

if __name__=="__main__":
    main()
