// Renders logo, icons and splash from SVG. Usage: node tools/make_brand.js
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
const G=path.join(__dirname,'../game/assets'),W=path.join(__dirname,'../website/assets/img');fs.mkdirSync(W,{recursive:true});
const font=fs.readFileSync(G+'/fonts/LilitaOne.woff2').toString('base64');
const st=`<style>@font-face{font-family:L;src:url(data:font/woff2;base64,${font})}text{font-family:L;paint-order:stroke;stroke-linejoin:round}</style>`;
const man=(c,ink)=>{const p=(d,w,col)=>`<path d="${d}" fill="none" stroke="${col}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round"/>`;
 // flying kick, kicking to the right
 const back=['M-8 6 L-30 26 L-58 14','M-26 40 L-52 58 L-40 88'],front=['M0 0 L-28 42','M-26 40 L18 42 L66 30','M-6 4 L20 -10 L30 -40'];
 return back.map(d=>p(d,25,ink)).join('')+back.map(d=>p(d,14,'#c99600')).join('')+front.map(d=>p(d,26,ink)).join('')+front.map(d=>p(d,15,c)).join('')
 +`<circle cx="14" cy="-32" r="29" fill="${ink}"/><circle cx="14" cy="-32" r="23.5" fill="${c}"/>
 <path d="M-11 -44 L38 -47" stroke="#ff2e63" stroke-width="9"/><path d="M-10 -44 L-38 -34 M-10 -43 L-34 -20" stroke="#ff2e63" stroke-width="7" stroke-linecap="round"/>
 <circle cx="19" cy="-31" r="4" fill="${ink}"/><circle cx="31" cy="-31" r="4" fill="${ink}"/><path d="M12 -40 L23 -35 M37 -40 L28 -35" stroke="${ink}" stroke-width="3.6" stroke-linecap="round"/><path d="M18 -18 L33 -19" stroke="${ink}" stroke-width="3.4" stroke-linecap="round"/>`};
const word=(s,x0,y,size,col,adv,rs,dy)=>[...s].map((ch,i)=>`<text transform="translate(${x0+i*adv} ${y+(dy[i]||0)}) rotate(${rs[i]||0})" font-size="${size}" text-anchor="middle" fill="${col}" stroke="#0b0c12" stroke-width="${size*.17}">${ch}</text>`).join('');
const star=(x,y,r,c)=>{let d='';for(let i=0;i<22;i++){const a=i*Math.PI/11,q=i%2?r*.62:r*(1+.13*((i*7)%5)/4);d+=(i?'L':'M')+(x+Math.cos(a)*q)+' '+(y+Math.sin(a)*q)}return `<path d="${d}Z" fill="${c}"/>`};
const logo=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 480">${st}<g transform="skewX(-7) translate(42 0)">
${word('STICKMAN',95,178,168,'#f4f6fb',97,[-5,3,-2,4,-3,2,-4,3],[4,-3,2,0,4,-2,3,0])}
${star(770,322,112,'#ff2e63')}
${word('MAYHEM',100,382,206,'#ffc400',122,[-4,3,-3,4,-3,15],[0,5,-2,3,0,-14])}</g>
<g transform="translate(908 306) scale(-1.36 1.36) rotate(6)">${man('#ffc400','#0b0c12')}</g></svg>`;
const icon=(bg,k)=>`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432">${bg?`<rect width="432" height="432" fill="#ff2e63"/>${star(216,216,250,'#d91a4d')}${star(216,216,170,'#ff5c86')}`:''}<g transform="translate(${216-6*k} ${216-8*k}) scale(${k})">${man('#ffc400','#0b0c12')}</g></svg>`;
const bgOnly=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 432 432"><rect width="432" height="432" fill="#ff2e63"/>${star(216,216,250,'#d91a4d')}${star(216,216,170,'#ff5c86')}</svg>`;
const splash=`<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 900"><rect width="1600" height="900" fill="#0b0c12"/><svg x="350" y="230" width="900" height="432" viewBox="0 0 1000 480">${logo.replace(/^<svg[^>]*>/,'').replace(/<\/svg>$/,'')}</svg></svg>`;
(async()=>{const b=await chromium.launch(),p=await b.newPage();
 const r=async(svg,w,h,f)=>{await p.setViewportSize({width:w,height:h});await p.setContent(`<body style="margin:0;background:transparent">${svg.replace('<svg ',`<svg width="${w}" height="${h}" style="display:block" `)}</body>`);await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(80);await p.screenshot({path:f,omitBackground:true})};
 await r(logo,1000,480,G+'/images/logo.png');await r(splash,1600,900,G+'/images/splash.png');
 await r(icon(1,2.0),512,512,G+'/icons/icon.png');await r(icon(1,2.0),192,192,G+'/icons/icon_192.png');await r(icon(0,1.5),432,432,G+'/icons/adaptive_fg.png');await r(bgOnly,432,432,G+'/icons/adaptive_bg.png');
 await r(logo,1000,480,W+'/logo.png');await r(icon(1,2.0),180,180,W+'/icon-180.png');await r(icon(1,2.0),32,32,W+'/favicon-32.png');await r(icon(1,2.0),512,512,W+'/icon-512.png');
 await b.close()})();
