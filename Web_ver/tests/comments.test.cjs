const test=require('node:test');
const assert=require('node:assert/strict');
const {app}=require('./ui-harness.cjs');

const video='https://www.bilibili.com/video/BV1cjHK6GEJE/';
const html='<main class="video-container-v1"><section class="left-container"><div id="before"></div><div id="commentapp"><bili-comments></bili-comments></div><div id="after"></div></section><aside class="right-container"><div id="up-info"></div><div id="recommendations"></div></aside></main>';
function wideViewport(w){
  const media={matches:false,addEventListener(_,change){media.change=change;}};
  const match=w.matchMedia;
  w.matchMedia=query=>query.includes('1060px')?media:match(query);
  return media;
}

test('both comment enhancements are off by default',()=>{
  const a=app({url:video,html});
  try{
    const d=a.w.document;
    assert.equal(a.w.BiliSpace.state.prefs.videoCommentsTabs,false);
    assert.equal(a.w.BiliSpace.state.prefs.saveCommentImages,false);
    assert.equal(d.querySelector('#bili-space-comment-tabs'),null);
    assert.equal(d.querySelector('.left-container #commentapp').nextElementSibling.id,'after');
  }finally{a.close();}
});

test('right column preserves its children and switches the original comments with mouse, keyboard and hash',()=>{
  const a=app({url:video,html});
  try{
    const {w}=a,d=w.document;const media=wideViewport(w);
    const comments=d.querySelector('#commentapp'),host=comments.querySelector('bili-comments'),recommendations=d.querySelector('#recommendations');
    const shadow=host.attachShadow({mode:'open'});shadow.innerHTML='<input value="未发出的评论">';
    w.BiliSpace.update({videoCommentsTabs:true});
    const bar=d.querySelector('#bili-space-comment-tabs'),panel=d.querySelector('#bs-video-comments-panel');
    const [intro,comment]=bar.querySelectorAll('[role=tab]');
    assert.equal(intro.textContent,'简介');assert.equal(comment.textContent,'评论');
    assert.equal(bar.parentElement.className,'right-container');
    assert.equal(d.querySelector('#recommendations'),recommendations);
    assert.equal(panel.firstElementChild,comments);
    assert.equal(panel.hidden,true);assert.equal(intro.ariaSelected,'true');
    comment.click();assert.equal(panel.hidden,false);assert.equal(bar.dataset.tab,'comments');assert.equal(comment.ariaSelected,'true');
    comment.dispatchEvent(new w.KeyboardEvent('keydown',{key:'ArrowLeft',bubbles:true}));assert.equal(panel.hidden,true);assert.equal(d.activeElement,intro);
    w.history.pushState(null,'','#reply123');assert.equal(panel.hidden,false);
    media.matches=true;media.change();assert.equal(d.querySelector('#bili-space-comment-tabs'),null);assert.equal(comments.nextElementSibling.id,'after');
    media.matches=false;media.change();assert.equal(d.querySelector('#bs-video-comments-panel #commentapp'),comments);
    w.BiliSpace.acceptConfig({videoCommentsTabs:false});assert.equal(comments.previousElementSibling.id,'before');assert.equal(comments.nextElementSibling.id,'after');
    assert.equal(shadow.querySelector('input').value,'未发出的评论');
  }finally{a.close();}
});

test('right column tabs handle late comment hydration and replacement without duplicating comments',async()=>{
  const a=app({url:video,html:html.replace(/<div id="commentapp">.*?<\/div>/,'')});
  try{
    const {w}=a,d=w.document;wideViewport(w);w.BiliSpace.update({videoCommentsTabs:true});
    const newComments=d.createElement('div');newComments.id='commentapp';
    const mounted=new Promise((resolve,reject)=>{
      const observer=new w.MutationObserver(()=>{
        if(d.querySelector('#bs-video-comments-panel #commentapp')!==newComments)return;
        observer.disconnect();w.clearTimeout(timeout);resolve();
      });
      observer.observe(d.body,{childList:true,subtree:true});
      const timeout=w.setTimeout(()=>{observer.disconnect();reject(Error('评论区未移至右栏'));},5000);
    });
    d.querySelector('#after').before(newComments);
    await mounted;
    const newRight=d.createElement('aside');newRight.className='right-container';
    d.querySelector('.right-container').replaceWith(newRight);w.BiliSpace.syncRoute();
    assert.equal(newRight.querySelector('#commentapp'),newComments);
    const replacement=newComments.cloneNode();d.querySelector('#after').before(replacement);w.BiliSpace.syncRoute();
    assert.deepEqual([...d.querySelectorAll('#commentapp')],[replacement]);
    w.history.pushState(null,'','/history');assert.equal(replacement.nextElementSibling.id,'after');
  }finally{a.close();}
});

test('image menu is opt-in and matches attachments inside Bilibili comment shadow roots',()=>{
  const a=app({url:video,html});
  try{
    const {w}=a,d=w.document,thread=d.querySelector('bili-comments').attachShadow({mode:'open'});
    thread.innerHTML='<img id="attachment" src="//i0.hdslb.com/bfs/new_dyn/reply.png@200w.webp"><img id="avatar" src="https://i0.hdslb.com/bfs/face/avatar.png"><img id="external" src="https://i0.hdslb.com.example.org/bfs/new_dyn/reply.png">';
    const outside=d.createElement('img');outside.src='https://i0.hdslb.com/bfs/new_dyn/reply.png';d.querySelector('#up-info').append(outside);
    const rightClick=target=>target.dispatchEvent(new w.MouseEvent('contextmenu',{button:2,bubbles:true,composed:true,cancelable:true}));
    const menu=()=>d.querySelector('#bili-space-comment-image-menu');
    assert.equal(rightClick(thread.querySelector('#attachment')),true);assert.equal(menu(),null);
    w.BiliSpace.update({saveCommentImages:true});
    for(const target of [outside,thread.querySelector('#avatar'),thread.querySelector('#external')]){
      assert.equal(rightClick(target),true);assert.equal(menu(),null);
    }
    assert.equal(rightClick(thread.querySelector('#attachment')),false);
    assert.equal(menu().textContent,'保存图片…');
    menu().querySelector('button').dispatchEvent(new w.KeyboardEvent('keydown',{key:'Escape',bubbles:true}));assert.equal(menu(),null);
    rightClick(thread.querySelector('#attachment'));menu().querySelector('button').click();
    assert.equal(menu(),null);assert.equal(a.messages.some(m=>m.type==='save-comment-image'),false);
    const viewer=d.createElement('bili-photoswipe');d.body.append(viewer);
    const full=viewer.attachShadow({mode:'open'});full.innerHTML='<img src="https://i2.hdslb.com/bfs/album/reply.jpg">';
    assert.equal(rightClick(full.firstElementChild),false);assert.ok(menu());
    w.BiliSpace.acceptConfig({saveCommentImages:false});assert.equal(menu(),null);
  }finally{a.close();}
});
