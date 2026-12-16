import sys, time, pathlib
directory=pathlib.Path(sys.argv[1])
proc=pathlib.Path('/proc')/sys.argv[2]/'maps'
for i in range(1000):
    if not proc.is_file(): break
    text=proc.read_text()
    lines=[x for x in text.splitlines() if x.lower().endswith(('.dll','.exe','.addon64'))]
    if any('nvngx_dlssnr.dll' in x.lower() for x in lines):
        (directory/'nr-maps.txt').write_text('\n'.join(lines)+'\n')
        print('Collected NR module map')
        break
    time.sleep(0.01)
