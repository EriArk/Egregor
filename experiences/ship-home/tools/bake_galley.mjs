// SPDX-License-Identifier: GPL-3.0-or-later
// node tools/bake_galley.mjs /path/to/mise
// Re-run the MIT artwork at serving size. Chromium is only used at bake time.
import {execFileSync} from 'node:child_process'
import {mkdtempSync, readFileSync, rmSync, writeFileSync} from 'node:fs'
import {tmpdir} from 'node:os'
import {join} from 'node:path'
import {pathToFileURL} from 'node:url'

function paint(ids) {
  const a = Mise.art, garnish = a.COMPONENTS
  const canvas = document.createElement('canvas')
  canvas.width = 512 * 4
  canvas.height = 320 * 3
  const ctx = canvas.getContext('2d')
  const ellipse = (...args) => a.ellipse(ctx, ...args)
  function fillet() {
    a.vessel(ctx,'plate',0,0,1)
    garnish.greens(ctx,-74,-4,1.05)
    ctx.save()
    ctx.translate(15,0)
    ctx.rotate(-0.08)
    ctx.beginPath()
    ctx.moveTo(-84,0)
    ctx.bezierCurveTo(-84,-49,85,-23,85,0)
    ctx.bezierCurveTo(85,23,-84,49,-84,0)
    ctx.fillStyle='#ecaa61'
    ctx.fill()
    ctx.lineWidth=3
    ctx.strokeStyle='#643e30'
    ctx.stroke()
    ctx.clip()
    ctx.strokeStyle='#ffe4b0'
    for(let x=-73;x<80;x+=16) {
      ctx.beginPath()
      ctx.moveTo(x-8,-32)
      ctx.lineTo(x+3,0)
      ctx.lineTo(x-8,32)
      ctx.stroke()
    }
    ctx.restore()
    ellipse(66,-22,19,17,'#f8ce58')
    for(let i=0;i<8;i++) {
      const v=i*Math.PI/4
      ellipse(66+9*Math.cos(v),-22+8*Math.sin(v),7,3,'#fff4bf',v)
    }
  }
  const local = [
    fillet,
    () => {
      a.vessel(ctx,'wide',0,0,1,'#f6ece2')
      garnish.lettuce(ctx,0,0,1.10)
      garnish.shiso(ctx,-48,4,.87)
      garnish.tomato_wedges(ctx,0,10,1.1)
      garnish.cucumber_slices(ctx,24,-11,.78)
      garnish.basil(ctx,23,26,.66)
    },
    () => {
      a.vessel(ctx,'plate',0,0,1)
      garnish.pancake_stack(ctx,0,4,1.1)
      garnish.cream(ctx,0,-6,.89)
      garnish.butter(ctx,-6,-20,.85)
    },
    () => {
      a.vessel(ctx,'plate',0,0,1)
      garnish.greens(ctx,62,6,1.23)
      garnish.steak_slices(ctx,-25,3,1.05)
      garnish.garlic_chips(ctx,-25,3,.75)
    }
  ]
  const dishes = ids.map(id => () => a.dish(ctx,id,0,0,1,'all')).concat(local)
  dishes.forEach((draw,i) => {
    ctx.save()
    ctx.translate((i%4+.5)*512,(Math.floor(i/4)+.5)*320)
    ctx.scale(1.6,1.6)
    draw()
    ctx.restore()
  })
  document.body.textContent=canvas.toDataURL('image/png')
}

const assets = new URL('../assets/mise/',import.meta.url)
const ids = JSON.parse(readFileSync(new URL('cookbook.json',assets))).recipes.map(x=>x.id)
const js = ['core','art'].map(name=>readFileSync(join(process.argv[2],'js',name+'.js'),'utf8'))
const dir = mkdtempSync(join(tmpdir(),'galley-'))
try {
  const doc = join(dir,'gallery.html')
  writeFileSync(doc,'<!doctype html><body><script>'+js.join('\n')+'\n;('+paint+')('+JSON.stringify(ids)+')</script></body>')
  const html = execFileSync('chromium',['--headless','--disable-background-networking','--disable-gpu',
    '--user-data-dir='+dir,'--dump-dom',pathToFileURL(doc).href],{maxBuffer:4096*1024,encoding:'utf8'})
  const data = html.match(/<body>data:image\/png;base64,([a-zA-Z0-9+/=]+)<\/body>/)
  if(!data) throw Error('Mise did not render all twelve plates')
  writeFileSync(new URL('plates.png',assets),Buffer.from(data[1],'base64'))
} finally {
  rmSync(dir,{recursive:true,force:true})
}
