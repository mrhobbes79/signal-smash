import sys
from PIL import Image
# crop.py out.png scale  file x y w h [file x y w h ...]
o,s=sys.argv[1],float(sys.argv[2]); a=sys.argv[3:]; ims=[]
for i in range(0,len(a),5):
    x,y,w,h=map(int,a[i+1:i+5]); ims.append(Image.open(a[i]).convert('RGB').crop((x,y,x+w,y+h)).resize((int(w*s),int(h*s)),Image.LANCZOS))
W=sum(i.width for i in ims); H=max(i.height for i in ims); c=Image.new('RGB',(W,H)); X=0
for i in ims: c.paste(i,(X,0)); X+=i.width
c.save(o)
