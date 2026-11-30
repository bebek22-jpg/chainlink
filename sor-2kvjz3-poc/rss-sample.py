#!/usr/bin/env python3
"""Sample VmRSS/VmSize of a PID every 0.1s into a CSV until the PID dies
or the sampler is stopped (SIGTERM/SIGINT). Writes peak values to a file.

Usage: rss-sample.py <pid> <csv_out> <peak_out>
Peak file format: rss_kb=<n> vmsize_kb=<n>
"""
import signal
import sys
import time


def read_mem(pid):
    d = {}
    with open(f"/proc/{pid}/status") as sf:
        for line in sf:
            k, _, v = line.partition(":")
            d[k.strip()] = v.strip()
    return int(d["VmRSS"].split()[0]), int(d["VmSize"].split()[0])


def main():
    pid = sys.argv[1]
    csv_out = sys.argv[2]
    peak_out = sys.argv[3]
    stop = {"flag": False}

    def _handler(signum, frame):
        stop["flag"] = True

    signal.signal(signal.SIGTERM, _handler)
    signal.signal(signal.SIGINT, _handler)

    peak_rss = 0
    peak_vm = 0
    start = time.time()
    with open(csv_out, "w") as f:
        f.write("t_s,rss_kb,vmsize_kb\n")
        while not stop["flag"]:
            try:
                rss, vm = read_mem(pid)
            except (FileNotFoundError, KeyError, ValueError):
                break
            t = time.time() - start
            f.write(f"{t:.1f},{rss},{vm}\n")
            f.flush()
            peak_rss = max(peak_rss, rss)
            peak_vm = max(peak_vm, vm)
            time.sleep(0.1)
    with open(peak_out, "w") as pf:
        pf.write(f"rss_kb={peak_rss} vmsize_kb={peak_vm}\n")
    print(f"PEAK rss_kb={peak_rss} vmsize_kb={peak_vm}")


if __name__ == "__main__":
    main()
