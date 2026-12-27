function $(id){return document.getElementById(id)}
async function api(url,opts){
  opts=opts||{};var h={'content-type':'application/json'};if(opts.key)h['x-admin-key']=opts.key;
  var r=await fetch(url,{method:opts.method||'GET',headers:h,body:opts.body?JSON.stringify(opts.body):undefined});
  if(r.status===204)return{};
  var d=await r.json().catch(function(){return{}});
  if(!r.ok)throw new Error(d.error||'Something went wrong');
  return d;
}
// Renders a card. User text is always set with textContent.
function drawPass(el,card,member){
  var before=el.dataset.stamps===undefined?null:+el.dataset.stamps,has=member?member.stamps:3;el.dataset.stamps=has;
  el.textContent='';el.className='pass';el.style.background=card.bg;el.style.color=card.fg;el.style.setProperty('--a',card.accent);
  function make(tag,cls,text,parent){var e=document.createElement(tag);if(cls)e.className=cls;if(text!==undefined)e.textContent=text;(parent||el).appendChild(e);return e}
  var top=make('div','top'),name=make('span','',undefined,top);
  if(card.logo){var img=make('img','',undefined,name);img.src=card.logo;img.alt=''}
  name.appendChild(document.createTextNode(card.business||'Your business'));
  var count=make('span','',undefined,top);count.style.textAlign='right';
  make('div','lab','Stamps',count);var n=make('div','count',undefined,count);make('b','',String(has),n);n.appendChild(document.createTextNode('/'+card.goal));
  var dots=make('div','dots');
  // Empty stamps show their number, the last one a present. A full stamp is the tree.
  for(var i=0;i<card.goal;i++){
    var on=i<has,last=i===card.goal-1;
    var dot=make('i',(on?'on':'')+(last?' gift':'')+(on&&before!==null&&i>=before?' new':''),on?undefined:last?'🎁':String(i+1),dots);
    if(on){var tree=make('img','',undefined,dot);tree.src='/tree-cut.png';tree.alt=''}
  }
  var left=card.goal-has;
  make('div','cheer',left<=0?'🎉 Your reward is ready!':left===1?'Just 1 more to go!':left+' more to go');
  make('div','lab','Reward');make('div','',card.reward||'Your reward');
  if(member){make('div','lab','Cardholder').style.marginTop='10px';make('div','',member.name)}
}
function drawQr(el,value){var q=qrcode(0,'M');q.addData(value);q.make();el.innerHTML=q.createSvgTag({scalable:true,margin:0})}
