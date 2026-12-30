// @id          block-words
// @name        屏蔽关键词
// @version     1.0.0
// @description 首页、推荐、评论、弹幕里带这些词的都不显示
api.settings.define([{ key: 'words', type: 'text', label: '不想看到的词', hint: '用空格隔开', default: '' }]);
const bad = text => String(api.settings.get('words') || '').split(/\s+/).some(w => w && String(text || '').includes(w));
api.wrap('home', (original, cards) => original(cards).filter(c => !bad(c.title)));
api.wrap('related', (original, list) => original(list).filter(v => !bad(v.title)));
api.wrap('comments', (original, list) => original(list).filter(c => !bad(c.text)));
api.wrap('danmaku', (original, list) => original(list).filter(d => !bad(d.text)));
