"""消息中心的自动测试，用本机的假 B站。用法：python tests/inbox.py [exe] [notes 或 letters]。不写哪一段就两段同时跑。"""
import os, subprocess, sys
part = sys.argv.pop(2) if len(sys.argv) > 2 else ''
if part: os.environ['BILI_SMOKE_DIR'] = os.path.join(os.environ.get('BILI_SMOKE_DIR') or os.environ['TEMP'], 'inbox-' + part); os.makedirs(os.environ['BILI_SMOKE_DIR'], exist_ok=True)
import fake
from fake import KEY, play, posts, trouble
if not part:
    runs = [subprocess.Popen([sys.executable, '-X', 'utf8', __file__, str(fake.exe), k], stdout=subprocess.PIPE, stderr=subprocess.STDOUT) for k in ('notes', 'letters')]
    said = [r.communicate()[0].decode('utf-8', 'replace').strip() for r in runs]
    print('\n'.join(said)); sys.exit(any(r.returncode for r in runs))
fake.films()
fake.spacing = True
fake.plays = [[('in', '1001')]] * 9

look = {'call': 'inboxState', 'print': True}
size, login = {'size': [1178, 806], 'wait': 1300}, [{'click': 'account', 'wait': 3600}, {'move': [500, 790], 'wait': 600}]
go = lambda what={}, wait=900: {'call': 'inboxTo', 'arg': what, 'wait': wait}
click = lambda name, wait=600: {'click': name, 'wait': wait}
hover = lambda name, wait=500: {'move': name, 'wait': wait}
key = lambda code, wait=600: {'key': code, 'wait': wait}
type_ = lambda text: {'type': text, 'wait': 100}
back = {'click': 'goBack', 'wait': 800}
ENTER = 0x01000004
def run(name, steps):
    got, spots = play(name, steps); return [g for g in got if 'inbox' in g], spots
def sent(path): return [{k: v for k, v in f.items() if k not in ('csrf', 'csrf_token', 'build', 'mobi_app', 'platform')} for p, f in posts if p == path]


if part == 'notes':
    (guest, reply, liked, wrote, dropped, film, back_, at, love, detail, bond, system, config, added, removed), _ = run('notes', [size, click('messages', 900), look, *login, go({'tab': 'reply'}, 1200), look, click('act-like', 500), look,
        click('act-reply', 500), type_('谢谢'), click('noticeSend', 700), look, hover('notice-999'), {'click': 'act-reply', 'wait': 10}, {'click': 'act-reply', 'wait': 300}, {'call': 'inboxScroll', 'arg': 0, 'wait': 200}, hover('notice-1000'), click('act-delete', 600), click('inboxYes', 700), look, click('notice-999', 1800), look, back, look,
        click('inbox-at', 900), look, click('inbox-love', 900), look, click('notice-499', 900), look, click('loveBond-1', 500), look, click('inbox-system', 1200), look, click('inbox-config', 900), click('rule-set_at-2', 500), look, click('blockAdd', 400), type_('新词'), key(ENTER, 700), look, click('blockWide', 400), hover('word-0', 400), click('blockDrop-0', 500), click('inboxYes', 700), look])
    assert guest['guest'] and guest['route'] == 'inbox' and guest['tab'] == 'reply', guest['route']
    assert reply['count'] == 25 and reply['done'] and reply['cut'] == '998' and reply['badges'][0] == 0 and reply['badges'][1] == 1, (reply['count'], reply['cut'], reply['badges'])
    assert reply['first']['did'] == '对我的视频发表了评论' and reply['first']['url'].endswith('#reply300') and reply['last']['did'] == '对我的弹幕发表了评论', (reply['first'], reply['last'])
    assert liked['first']['liked'] and sent('/x/v2/reply/action') == [{'oid': '100', 'type': '1', 'rpid': '300', 'action': '1'}], sent('/x/v2/reply/action')
    assert wrote['writing'] == '' and sent('/x/v2/reply/add') == [{'oid': '100', 'type': '1', 'message': '谢谢', 'scene': 'msg', 'plat': '1', 'from': 'im-reply', 'root': '300', 'parent': '300'}], (wrote['writing'], sent('/x/v2/reply/add'))
    assert dropped['count'] == 24 and dropped['first']['id'] == '999' and sent('/x/msgfeed/del') == [{'tp': '1', 'id': '1000'}], (dropped['count'], sent('/x/msgfeed/del'))
    assert film['route'] == 'video' and film['video'] == fake.bv(1) and film['mark'] == '301' and back_['route'] == 'inbox' and back_['count'] == 24, (film['route'], film['mark'], back_['count'])
    assert at['tab'] == 'at' and at['first']['did'] == '在评论中@了我' and love['count'] >= 23 and love['first']['did'] == '赞了我的评论', (at['first'], love['count'], love['first'])
    assert detail['what'] == {'tab': 'love', 'card': '499'} and detail['people'] >= 20 and sent('/x/relation/modify')[0]['act'] == '1' and sent('/x/relation/modify')[0]['fid'] == '9001', (detail['what'], detail['people'], sent('/x/relation/modify'))
    assert system['count'] == 9 and system['notes'][0]['title'] == '通知标题0' and '点这里</a>' in system['notes'][0]['html'] and '网页链接' in system['notes'][1]['html'] and not system['badges'][3], (system['count'], system['notes'], system['badges'])
    assert config['rules']['set_at'] == 2 and sent('/link_setting/v1/link_setting/set') == [{'set_at': '2'}] and sent('/x/im/link_setting/add_block_word') == [{'content': '新词'}] and sent('/x/im/link_setting/del_block_word') == [{'content': '新词'}] and '新词' not in fake.words, (config['rules'], sent('/link_setting/v1/link_setting/set'), fake.words)

if part == 'letters':
    fake.Image.new('RGB', (640, 360), 'teal').save(fake.work / 'up.png')
    first, mine = f'letter_{KEY + 24}', lambda n: KEY + 200 + n
    (list_, chat, old, answered, failed, recalled, erased, photo, topped, quiet, dropped, box, limit, space), spots = run('letters', [size, *login, click('messages', 900), click('inbox-whisper', 1500), look, click('talk-1_9001', 1300), look, {'move': [760, 350], 'wait': 100}, {'wheel': 1200, 'wait': 1300}, {'wheel': 1200, 'wait': 1300}, look, {'where': first}, {'wheel': -9600, 'wait': 1200},
        click('letterWords', 200), type_('你好[doge]'), key(ENTER, 3200), look, type_('发不出去'), key(ENTER, 900), look, {'context': f'say_{mine(43)}', 'wait': 500}, click('letter-recall', 900), look, {'context': f'say_{KEY + 144}', 'wait': 500}, click('letter-delete', 500), click('inboxYes', 600), look,
        {'call': 'giveFiles', 'arg': [(fake.work / 'up.png').as_uri()], 'wait': 1500}, look, click('letterDots', 500), click('letter-top', 600), look, click('letterDots', 500), click('letter-quiet', 600), look, hover('talk-1_9000', 600), click('talkDrop-1_9000', 700), look, go({'tab': 'whisper', 'box': 2}, 1200), look, go({'tab': 'whisper', 'mid': '9003'}, 1000), look, {'call': 'spaceTo', 'arg': ['7', 'home'], 'wait': 1500}, click('spaceTalk', 1200), look])
    assert list_['talks'][0] == '1_9004' and len(list_['talks']) == 16 and 'box2' in list_['talks'] and 'box3' in list_['talks'] and 'box5' not in list_['talks'], list_['talks']
    kinds = [c['kind'] for c in chat['chat']]
    assert chat['who'] == '小明1' and kinds[-9:] == ['picture', 'picture', 'film', 'card', 'post', 'notice', 'tip', 'tip', 'odd'], kinds
    assert chat['chat'][-2]['text'] == '你撤回了一条消息' and sent('/session_svr/v1/session_svr/update_ack')[0] == {'talker_id': '9001', 'session_type': '1', 'ack_seqno': '43'}, (chat['chat'][-2], sent('/session_svr/v1/session_svr/update_ack'))
    assert len(old['chat']) > 30 and -400 < spots[first][1] < 1200, ('往上翻时不能跳', len(old['chat']), spots[first])
    say = [f for p, f in posts if p.endswith('/send_msg')]
    assert say[0]['msg[content]'] == '{"content":"你好[doge]"}' and say[0]['msg[receiver_id]'] == '9001' and say[0]['msg[sender_uid]'] == '1001' and len(say[0]['msg[dev_id]']) == 36, say[0]
    assert [c['text'] for c in answered['chat'][-2:]] == ['你好[doge]', '对方回的话'] and answered['chat'][-2]['key'] == str(mine(43)) and answered['chat'][-2]['state'] == '', answered['chat'][-2:]
    assert failed['chat'][-1]['state'] == 'error' and failed['chat'][-1]['text'] == '发不出去', failed['chat'][-1]
    assert say[2]['msg[msg_type]'] == '5' and say[2]['msg[content]'] == str(mine(43)) and recalled['chat'][-3]['text'] == '你撤回了一条消息', (say[2], recalled['chat'][-3:])
    assert len(erased['chat']) == len(recalled['chat']) - 1 and not any(c['key'] == str(KEY + 144) for c in erased['chat']), len(erased['chat'])
    assert [c['state'] for c in photo['chat'][-3:] if c['kind'] == 'picture' and c['mine']] == [''] and '"imageType":"png"' in say[3]['msg[content]'] and b'name="biz"\r\n\r\nim' in fake.uploads[0], (photo['chat'][-3:], say[-1])
    assert answered['talks'][1] == '1_9001' and topped['talks'][0] == '1_9001' and sent('/session_svr/v1/session_svr/set_top') == [{'talker_id': '9001', 'session_type': '1', 'op_type': '0'}] and sent('/link_setting/v1/link_setting/set_msg_dnd') == [{'uid': '1001', 'dnd_uid': '9001', 'setting': '1'}], (topped['talks'], sent('/session_svr/v1/session_svr/set_top'), sent('/link_setting/v1/link_setting/set_msg_dnd'))
    assert '1_9000' not in dropped['talks'] and sent('/session_svr/v1/session_svr/remove_session') == [{'talker_id': '9000', 'session_type': '1'}], dropped['talks']
    assert box['talks'] == ['1_9050', '1_9051', '1_9052'] and limit['limit'] == '该用户已被封禁～' and space['what'] == {'tab': 'whisper', 'mid': '7'}, (box['talks'], limit['limit'], space['what'])

assert not trouble, sorted(set(trouble))
print('通过：' + dict(notes='消息：回复、@、赞、赞的详情、系统通知、设置、屏蔽词', letters='私信：会话、聊天、往前翻、发送、撤回、删除、发图、置顶、免打扰、折叠')[part])
