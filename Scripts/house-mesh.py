"""Build six per-part thickness maps from the original transparent artwork.
Usage from project root: python Scripts/house-mesh.py /path/to/bdfz-beasts/public
Preserve the original compressed paint without transcoding.
"""
import json
from pathlib import Path
import shutil
import subprocess
import sys

import cv2
import numpy as np

source = Path(sys.argv[1]).resolve()
subprocess.run(['git','-C',source,'diff','--exit-code','4017186','--','motion'],check=True)
atlas = json.loads((source/'motion/rig.mjs').read_text().split('const atlas=')[1].split('const {sin:')[0])
houses = 'gewu zhizhi chengyi zhengxin mingde zhishan xinmin xijing hongyi'.split()
for house, rects in zip(houses,atlas,strict=True):
    path = source / f'motion/{house}.webp'
    rgba = cv2.imread(str(path),cv2.IMREAD_UNCHANGED)
    assert rgba.shape == (1024,1536,4)
    shutil.copyfile(path, f'Beasts/{house}-skin.webp')
    # Store normalized UVs and six independent round sections. The rim
    # meets at radius zero. Use a semicircle across each solid core.
    with open(f'Beasts/{house}.mesh','wb') as out:
        (np.array(rects,dtype='<f4')/[1536,1024,1536,1024]).astype('<f4').tofile(out)
        for i,(x,y,w,h) in enumerate(rects):
            mask = np.pad((rgba[y:y+h,x:x+w,3]>94).astype(np.uint8),1)
            if house=='xijing' and i==0: mask[int(h*.62):,int(w*.86):]=0
            if house=='xijing' and i==1: mask[:int(h*.56),:int(w*.14)]=0
            dist = cv2.distanceTransform(mask,cv2.DIST_L2,5)[1:-1,1:-1]
            q = cv2.resize(dist,(64,64),interpolation=cv2.INTER_AREA)
            q = cv2.GaussianBlur(q,(5,5),.95)
            q = np.clip(q/max(1,q.max()*1.13),0,1)
            thickness = np.sqrt(q*(2-q))*np.minimum(q*13,1)
            np.rint(thickness*255).astype(np.uint8).tofile(out)
