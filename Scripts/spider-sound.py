#!/usr/bin/env python3
"""Gentle fictional spider stridulation. Original non-musical foley."""
import math,struct,wave,random,sys
rate=24000
rng=random.Random(1729)
old=0
with wave.open(sys.argv[1],"wb") as f:
    f.setparams((1,2,rate,0,"NONE","not compressed"))
    data=[]
    for i in range(int(rate*.38)):
        t=i/rate
        n=rng.uniform(-1,1); hp=n-old;old=n
        env=sum(math.exp(-((t-c)/.016)**2) for c in (.07,.15,.24))
        carrier=math.sin(2*math.pi*(620*t+210*t*t))
        sample=max(-1,min(1,env*(.065*hp+.065*carrier)))
        data.append(struct.pack("<h",int(sample*32767)))
    f.writeframes(b"".join(data))
