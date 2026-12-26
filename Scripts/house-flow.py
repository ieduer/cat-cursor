"""Derive motion vectors only. Never write or resample the colour artwork on disk."""
from pathlib import Path
import cv2
import numpy as np

cv2.setNumThreads(2)
grid = 40
resolution = 144

def features(bgra):
    y = cv2.cvtColor(bgra, cv2.COLOR_BGRA2GRAY).astype(np.float32)
    return ((.64*y+80)*(bgra[:,:,3]/255)).astype(np.uint8)

def motion(a,b):
    flow = cv2.calcOpticalFlowFarneback(a,b,None,.5,4,19,4,5,1.2,0)
    flow = cv2.GaussianBlur(flow,(7,7),1.6)
    return cv2.resize(flow,(grid,grid),interpolation=cv2.INTER_AREA)

for path in sorted(Path("Beasts").glob("*.webp")):
    if path.stem.endswith("-icon"):
        continue
    im=cv2.imread(str(path),cv2.IMREAD_UNCHANGED)
    assert im.shape == (3456,3456,4)
    f=cv2.resize(features(im),(12*resolution,)*2,interpolation=cv2.INTER_AREA)
    cells=f.reshape(12,resolution,12,resolution).transpose(0,2,1,3).reshape(144,resolution,resolution)
    fields=[]
    for i,a in enumerate(cells):
        b=cells[i//24*24+(i+1)%24]
        pair=np.concatenate([motion(a,b),motion(b,a)],axis=2)
        fields.append(np.clip(np.rint(128+4*pair),0,255).astype(np.uint8))
    atlas=np.stack(fields).reshape(12,12,grid,grid,4).transpose(0,2,1,3,4)
    atlas.tofile(path.with_suffix(".flow"))
    print(path.stem,atlas.nbytes,flush=True)
