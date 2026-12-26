"""Compile the painted 九院爭鋒 exposures with their original renderer in Chrome.
Usage: python Scripts/house-atlas.py /path/to/bdfz-beasts/public Beasts
Requires playwright, Google Chrome and the original artwork checkout at 4017186.
"""
import base64
from pathlib import Path
import sys
import subprocess
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright

source = Path(sys.argv[1]).resolve()
target = Path(sys.argv[2])
subprocess.run(["git", "-C", str(source), "diff", "--quiet", "4017186", "--",
                "cels", "motion"], check=True)
target.mkdir(exist_ok=False)
houses = "gewu zhizhi chengyi zhengxin mingde zhishan xinmin xijing hongyi".split()


def serve(route):
    name = urlsplit(route.request.url).path.lstrip("/")
    if not name:
        return route.fulfill(content_type="text/html", body="<!doctype html>")
    if name in {"motion/cels.mjs", "motion/exposure.mjs", "motion/frames.mjs"}:
        return route.fulfill(path=source / name, content_type="text/javascript")
    if name in {f"cels/{key}-{m}.webp" for key in houses for m in range(6)}:
        return route.fulfill(path=source / name, content_type="image/webp")
    return route.abort()


with sync_playwright() as pw:
    browser = pw.chromium.launch(channel="chrome")
    try:
        for i, key in enumerate(houses):
            page = browser.new_page()
            page.route("**/*", serve)
            page.goto("http://127.0.0.1/")
            frames = page.evaluate("""async ([id,i]) => {
              const {count,pose,rectangle,paint}=await import('/motion/cels.mjs')
              const h={id,i}, cells=[], size=288
              let left=0,right=0,top=0,bottom=0
              for(let m=0;m<6;m++) {
                if(count(h,m)!==24) throw Error('Unexpected exposure count')
                const img=new Image()
                img.src='/cels/'+id+'-'+m+'.webp'
                await img.decode()
                for(let f=0;f<24;f++) {
                  const a=pose(h,m,(f+.5)/24), r=rectangle(a)
                  left=Math.min(left,r.left);right=Math.max(right,r.left+r.w)
                  top=Math.min(top,r.top);bottom=Math.max(bottom,r.top+r.h)
                  cells.push({a,img})
                }
              }
              const sheet=document.createElement('canvas'),thumb=document.createElement('canvas')
              sheet.width=sheet.height=12*size
              thumb.width=thumb.height=144
              const c=sheet.getContext('2d'), scale=(size-8)/Math.max(right-left,bottom-top)
              c.imageSmoothingQuality='high'
              cells.forEach(({a,img},n)=>{
                c.setTransform(scale,0,0,scale,
                  (n%12+.5)*size-scale*(left+right)/2,
                  (Math.floor(n/12)+.5)*size-scale*(top+bottom)/2)
                paint(c,img,a)
              })
              thumb.getContext('2d').drawImage(sheet,0,10*size,size,size,0,0,144,144)
              return [sheet,thumb].map(el=>el.toDataURL('image/webp',.96).split(',')[1])
            }""", [key, i])
            for suffix, data in zip(["", "-icon"], frames, strict=True):
                (target / f"{key}{suffix}.webp").write_bytes(base64.b64decode(data))
            print(key, flush=True)
            page.close()
    finally:
        browser.close()
