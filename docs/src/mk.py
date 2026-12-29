# Fills docs/index.html and docs/benchmarks.md from results/geo-0.1.1-*.csv and the texts in this folder.
# Usage, from the root of the project: python3 docs/src/mk.py
import csv,json,os
M=[('Apple M4 Max','mac'),('Intel Xeon E5-1620 v3','xeon-e5'),('NVIDIA GB10','gb10'),('Intel Xeon W-2133, Windows','xeon-w')]
data={};out=[];join={}
for name,f in M:
    low={};order=[]
    for r in csv.reader(open(f'results/geo-0.1.1-{f}.csv')):
        if r[1].startswith(('join','build points','one zone')):
            join.setdefault(r[1],{}); join[r[1]][name]=min(join[r[1]].get(name,9e9),float(r[6])); continue
        k=(int(r[3]),r[1],r[2])
        if k not in low: low[k]={}; order.append(k)
        low[k][r[0]]=min(low[k].get(r[0],9e9),float(r[6]))
    plain=[k for k in order if not k[1].startswith('threads')]; thr=[k for k in order if k[1].startswith('threads')]
    wl=list(dict.fromkeys(k[1:] for k in plain))
    ks=[(v,*w) for w in wl for v in (10,100,1000,10000)]+sorted(thr,key=lambda k:(k[2],int(k[1][8:])))
    assert len(ks)==len(order)
    data[name]=[[*k,low[k]] for k in ks]
    rust='geo' in low[ks[0]]
    out.append(f"### {name}\n\n| Workload | Vertices | Blood | Zen C | GEOS |{' Rust `geo` |' if rust else ''} Blood / GEOS | Blood / Zen C |\n|---|---:|---:|---:|---:|{'---:|' if rust else ''}---:|---:|")
    for k in ks:
        t=low[k]; n=f"{k[1]}, {k[2]}" if not k[1].startswith('threads') else f"{k[1][8:]} thread{'s'*(k[1]!='threads-1')}, {k[2]}"
        out.append(f"| {n} | {k[0]:,} | {t['blood']:.3f} | {t['zenc']:.3f} | {t['geos']:.3f} |"+(f" {t['geo']:.3f} |" if rust else '')+f" {t['blood']/t['geos']:.2f} | {t['blood']/t['zenc']:.2f} |")
    out.append('')
s=open('docs/src/page.html').read(); assert s.count('/*DATA*/null')==1
open('docs/index.html','w').write(s.replace('/*DATA*/null',json.dumps(data,separators=(',',':'))).replace('@@JOINX@@',str(round(join['join of every pair'][M[0][0]]/join['join'][M[0][0]]))))
b=open('docs/src/benchmarks.head.md').read()
T={n:{(r[2],int(r[1][8:])):r[3]['blood'] for r in d if r[1].startswith('threads')} for n,d in data.items()}
rows=[]
for t in (1,4,6,8,10,12): rows.append(f"| {t} | "+' | '.join((f"{T[n][o,t]:.1f} ({T[n][o,1]/T[n][o,t]:.1f}×)" if (o,t) in T[n] else '') for n in T for o in('intersects','relate'))+' |')
J=[f"| {n} | "+' | '.join(f"{v[m]:.2f}" for m,_ in M)+' |' for n,v in join.items()]
import statistics as st,math
gm=lambda v:math.exp(sum(map(math.log,v))/len(v)); names=[m for m,_ in M]
R={m:{o:sorted(r[3]['blood']/r[3][o] for r in data[m]) for o in('geos','zenc')} for m in names}
G=['| | '+' | '.join(names)+' |','|---|'+'---:|'*4]
for o,n in(('geos','GEOS'),('zenc','Zen C')):
    G+=[f'| Faster than {n} | '+' | '.join(f"{sum(a<1 for a in R[m][o])} of {len(R[m][o])} rows" for m in names)+' |',
        f'| Blood / {n}, median | '+' | '.join(f"{st.median(R[m][o]):.2f}" for m in names)+' |',
        f'| Blood / {n}, lowest to highest | '+' | '.join(f"{R[m][o][0]:.2f} to {R[m][o][-1]:.2f}" for m in names)+' |']
def raw(p,f):
    low={}; all_={}
    for r in csv.reader(open(f'results/{p}-{f}.csv')):
        if r[1].startswith(('join','build points','one zone','threads')): continue
        k=(int(r[3]),r[1],r[2],r[0]); low[k]=min(low.get(k,9e9),float(r[6])); all_.setdefault(k,[]).append(float(r[6]))
    return low,all_
had=[(m,f) for m,f in M if os.path.exists(f'results/phase5-{f}.csv')]
N=['| Vertices | '+' | '.join(m for m,_ in had)+' |','|---:|'+'---:|'*len(had)]
new={m:raw('geo-0.1.1',f) for m,f in M}; mid={m:raw('phase6',f)[0] for m,f in M}; old={m:raw('phase5',f)[0] for m,f in had}
for v in(10,100,1000,10000,None): N.append(f"| {f'{v:,}' if v else 'All'} | "+' | '.join('%.2f'%gm([mid[m][k]/old[m][k] for k in old[m] if k[3]=='blood' and v in(None,k[0])]) for m in old)+' |')
L=['| Vertices | '+' | '.join(names)+' |','|---:|'+'---:|'*4]
for v in(10,100,1000,10000,None): L.append(f"| {f'{v:,}' if v else 'All'} | "+' | '.join('%.2f'%gm([new[m][0][k]/mid[m][k] for k in mid[m] if k[3]=='blood' and v in(None,k[0])]) for m in names)+' |')
P=['| | Blood | Zen C | GEOS | Rust `geo` |','|---|---:|---:|---:|---:|']
for m in names: P.append(f'| {m} | '+' | '.join((lambda x:f'{max(x):.1f} %' if x else '')([100*(max(a)/min(a)-1) for k,a in new[m][1].items() if k[3]==i]) for i in('blood','zenc','geos','geo'))+' |')
b=b.replace('@@MAIN@@','\n'.join(G)).replace('@@GAIN@@','\n'.join(N)).replace('@@GAIN011@@','\n'.join(L)).replace('@@SPREAD@@','\n'.join(P))
open('docs/benchmarks.md','w').write(b.replace('@@JOIN@@','\n'.join(J)).replace('@@THREADS@@','\n'.join(rows)).replace('@@TABLES@@','\n'.join(out).rstrip()))
