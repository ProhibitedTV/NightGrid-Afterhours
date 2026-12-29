# Vehicle transition profiling (#274)

[Preview 8 native replay, four raw captures and limitations](playtest/vehicle-8/README.md)

F8 starts the existing frame interval capture; F8 again saves CSV and, when vehicle transitions occurred, a paired `-vehicle-transitions.json` file beside it. No new per-frame disk writes, no change to the existing CSV format, and no timing records outside F8 capture. Max 256 transitions. Includes successful entry/exit and blocked exits, model ID, synchronous CPU stage durations, total CPU time, zero-based first subsequent CSV sample index, next 12 render intervals, peak and streaming time. Partial windows are explicitly marked. Adjacent transitions can overlap; measurements are not exclusive GPU attribution.

Native procedure: on RTX 3060 Windows, cold start, record F8 before first entry; enter/exit Cinder and Kestrel on curb and road at rest, repeat 20 times with warm resources, then attempt blocked/speed exits. Stop capture and attach CSV + JSON and build revision to #274. Compare rig reparent/animation, capsule visibility, clearance, door/audio, camera and log/HUD stages; inspect delayed render spikes separately from streaming time. Repeat after a targeted optimization. Do not assume shader compilation solely from a delayed spike. Headless tests validate the instrumentation, not hardware performance. No gameplay behavior changes or claimed hitch reduction yet.

## Offline analysis

Run `python tools/analyze_vehicle_trace.py path/to/capture.csv` with the paired sidecar beside it. Add `--baseline path/to/earlier.csv` for signed after-minus-before latency deltas. The report includes all/foot/driving and streaming-active/idle percentiles, transition groups by model/action/result, synchronous stage timings, complete 12-frame window peaks and worst event indices. Missing sidecars still permit overall frame analysis; malformed or mismatched sidecars fail rather than silently misattribute measurements. Partial windows are counted but excluded from peak comparisons. Use like-for-like hardware, graphics settings and scenarios; keep cold and warm runs separate. Negative latency deltas mean shorter measured intervals, not proof of a particular cause.

Run analyzer unit tests: `python -m unittest discover -s tools -p test_analyze_vehicle_trace.py`.
