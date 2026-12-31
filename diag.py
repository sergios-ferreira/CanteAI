import json,urllib.request,collections,concurrent.futures as cf
rows=json.load(open('assets/musicas/repertorio.json'))
def who(r):
    try:
        u='https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v='+r[3]
        return r[0], json.load(urllib.request.urlopen(u,timeout=20))['author_name']
    except Exception as e: return r[0], 'ERRO %s'%getattr(e,'code','')
res=list(cf.ThreadPoolExecutor(8).map(who,rows))
c=collections.Counter(a for _,a in res)
for a,n in c.most_common(45): print('CANAL',n,a,'|',', '.join(k for k,_ in collections.Counter(cat for cat,x in res if x==a).most_common(4)))
