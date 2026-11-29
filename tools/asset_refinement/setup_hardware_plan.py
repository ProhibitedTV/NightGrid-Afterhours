"""Advisory hardware tiers, never an authorization to install or render."""
import os
from pathlib import Path
import platform

GIB=1024
# Conservative pilot planning thresholds. They include working headroom
# but are not measured model memory requirements or production guarantees.
LLM_THRESHOLDS=(
    ("qwen2.5:7b",6),
    ("qwen3.5:9b",8),
    ("gemma4:12b",10),
    ("gemma4:26b-a4b",24),
)


def available_ram_mib():
    if platform.system()=="Windows":
        try:
            import ctypes
            class MemoryStatus(ctypes.Structure):
                _fields_=[("length",ctypes.c_ulong),("load",ctypes.c_ulong)]+[
                    (n,ctypes.c_ulonglong) for n in
                    ("total_phys","avail_phys","total_page","avail_page",
                     "total_virtual","avail_virtual","avail_extended_virtual")]
            status=MemoryStatus()
            status.length=ctypes.sizeof(status)
            if ctypes.windll.kernel32.GlobalMemoryStatusEx(ctypes.byref(status)):
                return status.avail_phys//(1024**2)
        except (AttributeError,OSError,ValueError):
            pass
        return None
    try:
        for line in Path("/proc/meminfo").read_text().splitlines():
            if line.startswith("MemAvailable:"):
                return int(line.split()[1])//1024
    except (OSError,ValueError,IndexError):
        pass
    try:
        return os.sysconf("SC_AVPHYS_PAGES")*os.sysconf("SC_PAGE_SIZE")//(1024**2)
    except (OSError,ValueError,AttributeError):
        return None


def recommend(gpus,ram_mib):
    ram=ram_mib if type(ram_mib) is int and ram_mib>=0 else None
    plan={"automatic_install":False,"production_enabled":False,
          "note":"Advisory free-memory snapshot and conservative pilot thresholds only; no model-fit or offline-load guarantee.",
          "llm":{"first_trial":[],"separate_trials":[]},
          "visual":"manual-validation-required",
          "music":"manual-validation-required"}
    if len(gpus)!=1:
        plan["gpu_state"]="unknown" if not gpus else "multiple-devices-need-explicit-selection"
        if ram is not None and ram>=16*GIB:
            plan["llm"]["separate_trials"]=[{"model":"qwen2.5:7b","mode":"manual CPU/offload trial"}]
        return plan
    row=gpus[0]
    total,free=row.get("total_mib"),row.get("free_mib")
    if type(total) is not int or type(free) is not int or not 0<=free<=total or total==0:
        plan["gpu_state"]="invalid-telemetry"
        return plan
    plan["gpu_state"]="single-device-observed"
    eligible=[name for name,minimum in LLM_THRESHOLDS if free>=minimum*GIB]
    pair=["qwen3.5:9b","gemma4:12b"]
    plan["llm"]["first_trial"]=pair if all(n in eligible for n in pair) else [
        n for n in ("qwen3.5:9b","qwen2.5:7b") if n in eligible][:1]
    plan["llm"]["separate_trials"]=[{"model":n,"mode":"sequential GPU candidate trial"}
        for n in eligible if n not in plan["llm"]["first_trial"]]
    if "gemma4:26b-a4b" not in eligible and ram is not None and ram>=32*GIB:
        plan["llm"]["separate_trials"].append({"model":"gemma4:26b-a4b",
            "mode":"manual capacity/offload trial; no fit claim"})
    if free>=8*GIB:
        plan["visual"]="sequential SDXL/TripoSR smoke candidate; verify CUDA and cache"
    if free>=8*GIB and ram is not None and ram>=16*GIB:
        plan["music"]="studio profile candidate; validate installed API and resource guards"
    if free>=8*GIB and ram is not None and ram>=24*GIB:
        plan["music_optional"]="studio-4b-cpu separate capacity trial"
    return plan
