import json,urllib.request,subprocess
rows=json.load(open('assets/musicas/repertorio.json'))
want=['PARTY TYME KARAOKE em português','PARTY TYME KARAOKE CHANNEL','Zoom Karaoke Official','Stingray Karaoke','PARTY TYME KARAOKE EN ESPAÑOL','Singer! Karaokê']
urls={}
for r in rows:
    if len(urls)==len(want): break
    try: d=json.load(urllib.request.urlopen('https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v='+r[3],timeout=20))
    except Exception: continue
    if d['author_name'] in want: urls[d['author_name']]=d['author_url']
import os; os.makedirs('out',exist_ok=True)
for n,(name,u) in enumerate(urls.items()):
    p=subprocess.run(['yt-dlp','--flat-playlist','--playlist-end','4000','--print','%(id)s\t%(view_count)s\t%(title)s',u+'/videos'],capture_output=True,text=True)
    open(f'out/{n}.tsv','w').write(p.stdout)
    print('LISTA',n,name,u,len(p.stdout.splitlines()),p.stderr[-200:].replace('\n',' '))
