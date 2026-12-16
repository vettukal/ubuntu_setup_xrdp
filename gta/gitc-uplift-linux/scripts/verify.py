import struct,pathlib,hashlib,re,sys
from pathlib import Path
root = Path(sys.argv[1])
for label in sys.argv[2:]:
 p=Path(label)
 nv=(p/'nvapi64.log').read_text(errors='replace').splitlines()
 rs=(p/'ReShade.log').read_text(errors='replace')
 wrappers=set(int(x,16) for x in re.findall(r'ID3D12Device::CreateCommandQueue\(this = ([0-9a-fA-F]+)',rs))
 assert len(wrappers)==1
 wrapper=next(iter(wrappers))
 calls=[x for x in nv if 'GetCudaIndependentDescriptorObject ({' in x]
 ok=sum('<-NvAPI_D3D12_GetCudaIndependentDescriptorObject: OK' in x for x in nv)
 print(label,len(calls),ok,calls[0],hex(wrapper))
 report=['DXVK-NVAPI and ReShade observations',f'ReShade D3D12 device: {wrapper:#x}',f'Descriptor requests with arguments: {len(calls)}',f'Successful replies: {ok}']
 first=calls[-1] if label!='control' else calls[6]
 report.extend(['All requests in trace order (excluding null capability probes)',*calls,'','Request selected for comparison'])
 dev=int(re.search(r'pDevice=ptr=(0x\w+)',first)[1],16)
 desc=int(re.search(r'desc=\{ptr=(\w+)',first)[1],16)
 report.extend([f'Selected request device: {dev:#x}',f'Matches wrapper in this process: {dev==wrapper}',f'Selected descriptor: {desc:#x}',f'If interpreted as a ReShade heap index: {(desc>>28)&0xfffffff}', ''])
 if label!='control':
  s=(p/'crash.dmp').read_bytes()
  assert s[:4]==b'MDMP'
  n,o=struct.unpack_from('<II',s,8)
  table={k:a for k,_,a in [struct.unpack_from('<III',s,o+12*i) for i in range(n)]}
  tid,code,ip=struct.unpack_from('<I4xI12xQ',s,table[6])
  assert int(first.split(':')[2],16)==tid and code==0xc0000005
  report.extend(['Minidump and module map',f'SHA256: {hashlib.sha256(s).hexdigest()}',f'Thread: {tid} ({tid:#x})',f'Exception: {code:#x}',f'Fault address: {ip:#x}'])
  at=table[4]
  maps=(p/'nr-maps.txt').read_text()
  for j in range(struct.unpack_from('<I',s,at)[0]):
   b,l,name=struct.unpack_from('<QI8xI',s,at+4+108*j)
   f=s[name+4:name+4+struct.unpack_from('<I',s,name)[0]].decode('utf-16-le',errors='replace')
   if any(t in f.lower() for t in ('dxgi.dll','nvapi64.dll','uplift','dlssnr','d3d12core.dll','_nvngx.dll')):
    assert any(x.startswith(f'{b:x}-') for x in maps.splitlines())
    report.append(f'{b:#x} to {b+l:#x} (exclusive)  '+f.split('phase4a')[-1])
   if b<=ip<b+l:
    assert f.endswith(r'test\dxgi.dll') and ip-b==0x148512
    report.append('*** Fault in app-local ReShade dxgi.dll at RVA '+hex(ip-b))
  print(*report[7:],sep='\n')
  report.append('')
 i=nv.index(first)
 report+=['NVAPI excerpt']+nv[i-3:i+2]+['','ReShade excerpt']+[x for x in rs.splitlines() if any(z in x for z in ['DLSS diagnostic context ','DLSS diagnostic DX12 create:','DLSS diagnostic DX12 evaluate: selected main; count 1;','CreateCommandQueue(this','Placement:','CreateFeature begin','Weight heap request','nr-fwd: CreateFeature','nr-fwd: EvaluateFeature #1 ', 'Init_Ext ok','adopted the loaded','snippet loaded','nr-fwd: model nvngx','nr-fwd: source'])]
 if label!='control':
  report+=['','Crash log']+[x for x in (p/'crashes.log').read_text().splitlines() if not x.startswith('  r')]
 (root/(label+'-evidence.txt')).write_text('\n'.join(report)+'\n')
