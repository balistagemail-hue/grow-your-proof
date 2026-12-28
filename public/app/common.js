function $(id){return document.getElementById(id)}
async function api(url,opts){
  opts=opts||{};var h={'content-type':'application/json'};if(opts.key)h['x-admin-key']=opts.key;
  var r=await fetch(url,{method:opts.method||'GET',headers:h,body:opts.body?JSON.stringify(opts.body):undefined});
  if(r.status===204)return{};
  var d=await r.json().catch(function(){return{}});
  if(!r.ok)throw new Error(d.error||'Something went wrong');
  return d;
}
// The picture on a full stamp. Cards made before this choice get the coffee cup.
var STAMPS={coffee:'<img class="cup" src="/cup.svg" alt="">',bakery:'<img class="cup" src="/croissant.svg" alt="">',hair:'<img class="cup" src="/scissors.svg" alt="">',snacks:'<img class="cup" src="/fries.svg" alt="">',cars:'<img class="cup" src="/car.svg" alt="">',flowers:'<img class="cup" src="/flower.svg" alt="">',tree:'<img class="cup" src="/tree-cut.png" alt="">'};
// Renders a card. User text is always set with textContent.
function drawPass(el,card,member){
  var before=el.dataset.stamps===undefined?null:+el.dataset.stamps,has=member?member.stamps:3;el.dataset.stamps=has;
  el.textContent='';el.className='pass';el.style.background=card.bg;el.style.color=card.fg;el.style.setProperty('--a',card.accent);
  function make(tag,cls,text,parent){var e=document.createElement(tag);if(cls)e.className=cls;if(text!==undefined)e.textContent=text;(parent||el).appendChild(e);return e}
  var top=make('div','top'),name=make('span','',undefined,top);
  // A logo takes the place of the name.
  if(card.logo){var img=make('img','brandlogo',undefined,name);img.src=card.logo;img.alt=card.business||'Logo'}
  else name.appendChild(document.createTextNode(card.business||'Your business'));
  var count=make('span','',undefined,top);count.style.textAlign='right';
  make('div','lab','Stamps',count);var n=make('div','count',undefined,count);make('b','',String(has),n);n.appendChild(document.createTextNode('/'+card.goal));
  var dots=make('div','dots');
  dots.style.setProperty('--cols',Math.ceil(card.goal/2)); // always two even rows
  // Empty stamps show their number, the last one a present. A full stamp shows the business's picture.
  var picture=Object.prototype.hasOwnProperty.call(STAMPS,card.icon)?STAMPS[card.icon]:STAMPS.coffee;
  for(var i=0;i<card.goal;i++){
    var on=i<has,last=i===card.goal-1;
    var dot=make('i',(on?'on':'')+(last?' gift':'')+(on&&before!==null&&i>=before?' new':''),on||last?undefined:String(i+1),dots);
    if(last&&!on)dot.innerHTML='<img class="cup" src="/gift.svg" alt="">';
    if(on)dot.innerHTML=picture; // one of the fixed pictures above, never user text
  }
  var left=card.goal-has;
  make('div','cheer',left<=0?'🎉 Your reward is ready!':left===1?'Just 1 more to go!':left+' more to go');
  make('div','lab','Reward');make('div','val',card.reward||'Your reward');
  if(member){make('div','lab','Cardholder').style.marginTop='10px';make('div','val',member.name)}
}
function drawQr(el,value){var q=qrcode(0,'M');q.addData(value);q.make();el.innerHTML=q.createSvgTag({scalable:true,margin:0})}
