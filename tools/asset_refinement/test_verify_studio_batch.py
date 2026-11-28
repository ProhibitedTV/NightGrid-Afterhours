import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/"audio"))
import verify_studio_batch as audit

class StudioBatchAuditTests(unittest.TestCase):
    def setUp(self):
        tmp=tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root=Path(tmp.name)
        checkpoint={"source_commit":"a"*40,"dit":audit.PROFILE["dit"],"lm":audit.PROFILE["lm"],
            "generation_profile":audit.PROFILE,
            "files_sha256":{model+"/model.safetensors":"b"*64 for model in
                            (audit.PROFILE["dit"],audit.PROFILE["lm"],"vae","Qwen3-Embedding-0.6B")}}
        self.put("checkpoint.json",checkpoint)
        checkpoint_hash=audit.digest(checkpoint)
        self.rows=[]
        self.audio={}
        for ident,job in audit.expected_jobs().items():
            spec={"job":job,"checkpoint":checkpoint_hash,"steps":audit.PROFILE["steps"],
                  "shift":3.0,"thinking":True,"instrumental":True,"batch_size":1,
                  "encoding":"pcm_s24le/48000/stereo","generation_profile":audit.PROFILE,
                  "source_format":"wav32"}
            wav=self.root/(ident+".wav")
            wav.write_bytes(ident.encode())
            info={"seconds":job["duration"],"sample_rate":48000,"channels":2,"bit_depth":24}
            self.audio[wav]=info
            row={"id":ident,"file":wav.name,"sha256":audit.sha(wav),"model":"ace-step",
                 "checkpoint":f'{audit.PROFILE["dit"]}+{audit.PROFILE["lm"]}; sha256:{checkpoint_hash}',
                 "fingerprint":audit.digest(spec),"generation_profile":audit.PROFILE,"source_format":"wav32",
                 "requested_seed":job["seed"],"requested_duration":job["duration"],
                 "scene":job["scene"],"direction":job["direction"],"audio":info}
            self.rows.append(row)
            self.put(ident+".json",row)
        self.manifest()
        patcher=patch.object(audit,"audio_info",side_effect=lambda p:self.audio[p])
        patcher.start()
        self.addCleanup(patcher.stop)

    def put(self,name,obj):
        (self.root/name).write_text(json.dumps(obj))

    def manifest(self):
        self.put("manifest.json",{"schema":1,"candidates":self.rows})

    def test_complete(self):
        before={p.name:p.read_bytes() for p in self.root.iterdir()}
        result=audit.verify(self.root)
        self.assertEqual((result["cues"],result["takes"]),(24,48))
        self.assertEqual(before,{p.name:p.read_bytes() for p in self.root.iterdir()})

    def test_duplicate_take(self):
        self.rows[-1]=self.rows[0]
        self.manifest()
        with self.assertRaisesRegex(ValueError,"duplicate"):
            audit.verify(self.root)

    def test_sidecar_mismatch(self):
        self.put(self.rows[0]["id"]+".json",{})
        with self.assertRaisesRegex(ValueError,"sidecar"):
            audit.verify(self.root)

    def test_wrong_spec_even_when_sidecar_matches(self):
        self.rows[0]["requested_seed"]=0
        self.put(self.rows[0]["id"]+".json",self.rows[0])
        self.manifest()
        with self.assertRaisesRegex(ValueError,"specification"):
            audit.verify(self.root)

    def test_audio_bytes(self):
        (self.root/self.rows[0]["file"]).write_bytes(b"tampered")
        with self.assertRaisesRegex(ValueError,"hash mismatch"):
            audit.verify(self.root)

    def test_format(self):
        self.audio[self.root/self.rows[0]["file"]]["bit_depth"]=16
        with self.assertRaisesRegex(ValueError,"format"):
            audit.verify(self.root)
