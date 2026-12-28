"""Capture numeric top-16 activity only. Replace PIDs with session-local IDs."""
import subprocess
import time

ids = {}
start = time.monotonic()
for i in range(13):
    time.sleep(max(0, start+i-time.monotonic()))
    rows = subprocess.check_output(['ps','-axo','pid=,pcpu=,rss='], text=True)
    samples = []
    for line in rows.splitlines():
        pid, cpu, rss = line.split()
        samples.append((round(float(cpu)*10), int(rss)//1024, int(pid)))
    for cpu, mib, pid in sorted(samples, reverse=True)[:16]:
        print(ids.setdefault(pid,len(ids)+1),cpu,mib)
