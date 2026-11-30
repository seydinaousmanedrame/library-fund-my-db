import re, subprocess, statistics, sys
mysql, script, out = sys.argv[1], sys.argv[2], sys.argv[3]
runs = []
logs = []
for i in range(4):
    r = subprocess.run([mysql, '-uroot', '-h127.0.0.1', '-P3307', '--default-character-set=utf8mb4', '-r'],
                       stdin=open(script, 'rb'), capture_output=True)
    txt = r.stdout.decode('utf-8', 'replace')
    logs.append(txt)
    tops = [l for l in txt.splitlines() if l.startswith('-> ')]
    times = []
    for l in tops:
        m = re.search(r'actual time=([0-9.e+-]+)\.\.([0-9.e+-]+)', l)
        times.append(float(m.group(2)))
    if i > 0:  # first run is warm-up
        runs.append(times)
med = [statistics.median(c) for c in zip(*runs)]
with open(out, 'w', encoding='utf-8') as f:
    f.write(logs[-1])
    f.write('\n-- runs (ms): %s\n-- median (ms): %s\n' % (runs, med))
print('runs', runs)
print('median', med)
