function $(id){return document.getElementById(id)}
async function api(url,opts){
  opts=opts||{};var h={'content-type':'application/json'};if(opts.key)h['x-admin-key']=opts.key;
  var r=await fetch(url,{method:opts.method||'GET',headers:h,body:opts.body?JSON.stringify(opts.body):undefined});
  if(r.status===204)return{};
  var d=await r.json().catch(function(){return{}});
  if(!r.ok){var x=new Error(d.error||'Something went wrong');x.status=r.status;throw x}
  return d;
}
// The picture on a full stamp. Cards made before this choice get the coffee cup.
var STAMPS={coffee:'<img class="cup" src="/cup.svg" alt="">',bakery:'<img class="cup" src="/croissant.svg" alt="">',hair:'<img class="cup" src="/scissors.svg" alt="">',snacks:'<img class="cup" src="/fries.svg" alt="">',cars:'<img class="cup" src="/car.svg" alt="">',flowers:'<img class="cup" src="/flower.svg" alt="">',tree:'<img class="cup" src="/tree-cut.png" alt="">',plain:'<b class="cup dot"></b>'};
// The fonts a business can choose for its card page and poster.
var FONT_NAMES={standard:'Standard',elegant:'Elegant',round:'Round',strong:'Strong',hand:'Handwritten'};
var FONTS={elegant:"'Playfair Display',serif",round:"'Baloo 2',sans-serif",strong:"'Oswald',sans-serif",hand:"'Caveat',cursive"};
(function(){var l=document.createElement('link');l.rel='stylesheet';l.href='https://fonts.googleapis.com/css2?family=Baloo+2:wght@500;800&family=Caveat:wght@600;700&family=Oswald:wght@500;700&family=Playfair+Display:wght@600;800&display=swap';document.head.appendChild(l)})();
function applyFont(el,key){
  var own=Object.prototype.hasOwnProperty.call(FONTS,key);
  el.classList.toggle('custom',own);if(own)el.style.setProperty('--font',FONTS[key]);
}
// Renders a card. User text is always set with textContent.
function drawPass(el,card,member,code){
  var before=el.dataset.stamps===undefined?null:+el.dataset.stamps,has=member?member.stamps:3;el.dataset.stamps=has;
  el.textContent='';el.className='pass';applyFont(el,card.font);el.style.background=card.bg;el.style.color=card.fg;el.style.setProperty('--a',card.accent);el.style.setProperty('--dot',card.dot||card.bg);
  function make(tag,cls,text,parent){var e=document.createElement(tag);if(cls)e.className=cls;if(text!==undefined)e.textContent=text;(parent||el).appendChild(e);return e}
  var top=make('div','top'),name=make('span','',undefined,top);
  // A logo takes the place of the name.
  if(card.logo){var img=make('img','brandlogo'+(card.logoBg==='none'?' bare':''),undefined,name);img.src=card.logo;img.alt=card.business||'Logo'}
  else name.appendChild(document.createTextNode(card.business||'Your business'));
  var dots=make('div','dots',undefined,make('div','panel'));
  dots.style.setProperty('--cols',Math.ceil(card.goal/2)); // always two even rows
  // Empty stamps show their number, the last one a present. A full stamp shows the business's picture.
  var picture=Object.prototype.hasOwnProperty.call(STAMPS,card.icon)?STAMPS[card.icon]:STAMPS.coffee;
  for(var i=0;i<card.goal;i++){
    var on=i<has,last=i===card.goal-1;
    var dot=make('i',(on?'on':'')+(last?' gift':'')+(on&&before!==null&&i>=before?' new':''),on||last?undefined:String(i+1),dots);
    if(last&&!on)dot.innerHTML='<img class="cup" src="/gift.svg" alt="">';
    // The business's own picture is set as an image address, so it can never run as code.
    if(on&&card.stamp){dot.textContent='';var own=make('img','cup',undefined,dot);own.src=card.stamp;own.alt=''}
    else if(on)dot.innerHTML=picture; // one of the fixed pictures above, never user text
  }
  var left=Math.max(0,card.goal-has),tally=make('div','tally');
  make('span','',left?'Remaining: '+left:'🎉 Your reward is ready!',tally);
  make('span','','Stamps: '+has+'/'+card.goal,tally);
  make('div','lab','Reward');make('div','val',card.reward||'Your reward');
  if(member){make('div','lab','Cardholder').style.marginTop='10px';make('div','val',member.name)}
  // The QR code is part of the card, on its own white block so it always scans.
  if(code)drawQr(make('div','code'),code);
}
// The stamp choice: our pictures, or the business's own upload.
var STAMP_NAMES={coffee:'Coffee',bakery:'Bakery',hair:'Hair',snacks:'Snacks',flowers:'Flowers',cars:'Cars',tree:'Tree',plain:'Coloured circle'};
// Makes a small picture of an upload. A photo with a background becomes a round stamp.
function readStamp(file,done,failed){
  var img=new Image();
  img.onload=function(){
    var size=200,c=document.createElement('canvas'),x=c.getContext('2d');c.width=c.height=size;
    var s=Math.min(size/img.width,size/img.height),w=img.width*s,h=img.height*s;
    x.drawImage(img,(size-w)/2,(size-h)/2,w,h);
    if(x.getImageData(Math.ceil((size-w)/2)+1,Math.ceil((size-h)/2)+1,1,1).data[3]===255){
      var r=Math.max(size/img.width,size/img.height);x.clearRect(0,0,size,size);x.beginPath();x.arc(size/2,size/2,size/2,0,7);x.clip();
      x.drawImage(img,(size-img.width*r)/2,(size-img.height*r)/2,img.width*r,img.height*r)}
    URL.revokeObjectURL(img.src);done(c.toDataURL('image/png'));
  };
  img.onerror=function(){failed('That file is not a picture we can read. Use PNG or JPEG.')};
  img.src=URL.createObjectURL(file);
}
// Draws the choices in el. onPick(icon, own) runs after every choice.
function stampPicker(el,name,icon,own,onPick,onError){
  el.textContent='';el.className='pick';
  function tile(value,label,picture){
    var l=document.createElement('label'),input=document.createElement('input'),t=document.createElement('span'),i=document.createElement('i');
    input.type='radio';input.name=name;input.value=value;input.checked=own?value==='own':value===icon;
    if(picture)i.innerHTML=picture;t.textContent=label;l.append(input,i,t);el.appendChild(l);return{input:input,box:i,label:l}
  }
  Object.keys(STAMP_NAMES).forEach(function(k){tile(k,STAMP_NAMES[k],STAMPS[k]).input.onchange=function(){icon=k;onPick(k,'')}});
  var mine=tile('own','Your own'),file=document.createElement('input');
  file.type='file';file.accept='image/png,image/jpeg';file.setAttribute('aria-label','Upload your own stamp');mine.label.appendChild(file);
  function show(){mine.box.textContent='';if(own){var p=document.createElement('img');p.src=own;p.alt='';mine.box.appendChild(p)}else mine.box.textContent='+'}
  show();
  mine.input.onchange=function(){if(own)onPick(icon,own);else file.click()};
  file.onchange=function(){if(this.files[0])readStamp(this.files[0],function(data){own=data;mine.input.checked=true;show();onPick(icon,own)},onError)};
}
function drawQr(el,value){var q=qrcode(0,'M');q.addData(value);q.make();el.innerHTML=q.createSvgTag({scalable:true,margin:0})}
