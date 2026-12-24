// Reproducible vector-style app icon; Node.js is only needed to regenerate it.
const fs = require('node:fs');
const zlib = require('node:zlib');
const path = require('node:path');
function crc32(buf) {
  let c = 0xffffffff;
  for (const byte of buf) {
    c ^= byte;
    for (let k=0;k<8;k++) c = (c >>> 1) ^ ((c & 1) ? 0xedb88320 : 0);
  }
  return (c ^ 0xffffffff) >>> 0;
}
function chunk(type, data) {
  const name=Buffer.from(type), len=Buffer.alloc(4), crc=Buffer.alloc(4);
  len.writeUInt32BE(data.length); crc.writeUInt32BE(crc32(Buffer.concat([name,data])));
  return Buffer.concat([len,name,data,crc]);
}
function rr(x,y,l,t,w,h,r) {
  const qx=Math.abs(x-l-w/2)-(w/2-r), qy=Math.abs(y-t-h/2)-(h/2-r);
  return Math.hypot(Math.max(qx,0),Math.max(qy,0))+Math.min(Math.max(qx,qy),0)<=r;
}
function color(x,y) {
  if (!rr(x,y,0.07,0.07,0.86,0.86,0.21)) return [0,0,0,0];
  const base=[Math.round(40+18*(1-y)),Math.round(62+27*(1-y)),Math.round(91+40*(1-y)),255];
  for (const [l,t,c] of [[.23,.23,[239,246,255,255]],[.53,.23,[239,246,255,255]],[.23,.53,[239,246,255,255]],[.53,.53,[114,206,228,255]]]) {
    if(rr(x,y,l,t,.24,.24,.055)) return c;
  }
  return base;
}
function png(n) {
  const row=1+n*4, buf=Buffer.alloc(n*row);
  for(let y=0;y<n;y++) for(let x=0;x<n;x++) {
    const accum=[0,0,0,0];
    for(let i=0;i<4;i++) for(let j=0;j<4;j++) {
      const c=color((x+(i+.5)/4)/n,(y+(j+.5)/4)/n);
      accum[3]+=c[3]; for(let k=0;k<3;k++) accum[k]+=c[k]*c[3];
    }
    const p=y*row+1+x*4;
    for(let k=0;k<3;k++) buf[p+k]=accum[3]?Math.round(accum[k]/accum[3]):0;
    buf[p+3]=Math.round(accum[3]/16);
  }
  const header=Buffer.alloc(13); header.writeUInt32BE(n,0);header.writeUInt32BE(n,4);header[8]=8;header[9]=6;
  return Buffer.concat([Buffer.from([137,80,78,71,13,10,26,10]),chunk('IHDR',header),chunk('IDAT',zlib.deflateSync(buf)),chunk('IEND',Buffer.alloc(0))]);
}
function iconChunk(type, bytes) {
  const h=Buffer.alloc(8);h.write(type,0,'ascii');h.writeUInt32BE(bytes.length+8,4);
  return Buffer.concat([h,bytes]);
}
const content=Buffer.concat([['ic07',128],['ic08',256],['ic09',512],['ic10',1024]].map(([type,n])=>iconChunk(type,png(n))));
const head=Buffer.alloc(8);head.write('icns');head.writeUInt32BE(content.length+8,4);
fs.writeFileSync(path.join(__dirname,'AppIcon.icns'),Buffer.concat([head,content]));
console.log('AppIcon.icns regenerated');
