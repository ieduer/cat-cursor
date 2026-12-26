// Offline construction of a thickness field. No pixel of the colour atlas
// is changed. Distances restart at every cel boundary so neighbours cannot bleed.
async function volume(data) {
  const image = new Image()
  image.src = 'data:image/webp;base64,' + data
  await image.decode()
  const canvas = document.createElement('canvas'), n = 64, width = n * 12
  canvas.width = canvas.height = width
  const g = canvas.getContext('2d')
  g.imageSmoothingQuality = 'high'
  g.drawImage(image,0,0,width,width)
  const rgba = g.getImageData(0,0,width,width).data
  const out = new Uint8Array(width*width), d = new Float32Array(n*n)
  const at = (x,y) => x<0||x>=n||y<0||y>=n ? 0 : d[y*n+x]
  for (let f=0;f<144;f++) {
    const start = (f%12)*n + Math.floor(f/12)*n*width
    for (let j=0;j<n;j++) for(let i=0;i<n;i++) {
      const a = rgba[(start+j*width+i)*4+3]/255
      d[j*n+i] = a<.48 ? a : Math.min(at(i-1,j)+1,at(i,j-1)+1,at(i-1,j-1)+1.414,at(i+1,j-1)+1.414)
    }
    for(let j=n-1;j>=0;j--) for(let i=n-1;i>=0;i--) {
      const k = j*n+i
      d[k] = Math.min(d[k],at(i+1,j)+1,at(i,j+1)+1,at(i-1,j+1)+1.414,at(i+1,j+1)+1.414)
    }
    for(let j=0;j<n;j++) for(let i=0;i<n;i++) {
      let sum=0
      for(let y=-2;y<=2;y++) for(let x=-2;x<=2;x++) sum+=(3-Math.abs(x))*(3-Math.abs(y))*at(i+x,j+y)
      const r=Math.min(1,sum/(81*15))
      out[start+j*width+i]=Math.round(255*Math.sin(r*Math.PI/2))
    }
  }
  let bytes=''
  for(let i=0;i<out.length;i+=4096)bytes+=String.fromCharCode(...out.subarray(i,i+4096))
  return btoa(bytes)
}
