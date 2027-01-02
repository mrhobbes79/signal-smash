import sys
from PIL import Image
o,cols,w=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]); fs=sys.argv[4:]; h=w*9//16; r=(len(fs)+cols-1)//cols; c=Image.new('RGB',(cols*w,r*h))
for i,f in enumerate(fs): c.paste(Image.open(f).convert('RGB').resize((w,h),Image.LANCZOS),((i%cols)*w,(i//cols)*h))
c.save(o)
