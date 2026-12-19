"""Summarise native Assembly replay. Keep acquisition separate from screen grabs."""
from pathlib import Path
import json
import sys
import numpy as np

def summary(folder):
    trace=np.genfromtxt(folder/"profile.csv",delimiter=",",names=True)
    ram=np.genfromtxt(folder/"drive-ram.csv",delimiter=",",names=True)
    log=(folder/"drive.log").read_text(encoding="utf8")
    assert "DRIVE SAVE PASS" in log and "forward_plus" in log and "vulkan" in log
    def profile(rows):
        stats={k:np.round(np.percentile(rows[k],[50,95,99,100]),3).tolist()
               for k in ["frame_ms","cpu_ms","gpu_ms","draws","triangles"]}
        stats.update(frames=int(rows.size),late=[int(np.sum(rows["frame_ms"]>limit))
                                              for limit in [1000/60,1000/30,50.]])
        return stats
    result={"drive":profile(trace),"ready_ms":float(log.split("LAND READY ms=")[1].split()[0]),
            "peak_rss_mib":float(round(ram["resident_bytes"].max()/2**20,2)),
            "peak_private_mib":float(round(ram["private_bytes"].max()/2**20,2)),
            "peak_video_mib":float(round(trace["video_bytes"].max()/2**20,2)),
            "pipeline_delta":int(np.ptp(trace["pipelines"]))}
    for a,b in [(0,900),(900,2600),(2600,3400)]:
        result[f"x_{a}_{b}"]=profile(trace[(trace["x"]>=a)&(trace["x"]<b)])
    (folder/"metrics.json").write_text(json.dumps(result,indent=2)+"\n")
    print(folder.name,result["drive"],result["ready_ms"],result["peak_rss_mib"],result["peak_video_mib"])
    print("segments",[v["frame_ms"] for k,v in result.items() if k.startswith("x_")])

if __name__=="__main__":
    for directory in sys.argv[1:]:
        summary(Path(directory))
