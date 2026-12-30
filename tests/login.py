"""登录的自动测试：本机起一个假 B站，把扫码、加账号、切换、退出、过期都走一遍。
用法：python tests/login.py [exe]。不联网，不碰真账号；窗口待在最底层。需要 PIL。"""
import json
import fake, qr
from fake import dead, keys, people, play, seen, trouble, work

# 每张二维码依次回什么；最后一项一直重复
fake.plays = [[86101, 86090, 86090, ('in', '1001')], [86038], [86101, ('in', '1002')], [86101], ['bad']]

look = {'call': 'report', 'print': True}
size, idle = {'size': [1178, 806], 'wait': 500}, {'move': [560, 700], 'wait': 700}

# ---- 第一次：扫码、看卡片、看收藏夹、过期换一张、加第二个账号
got, spots = play('first', [size, look, {'click': 'account', 'wait': 900}, {'where': 'loginCode'}, {'shot': 'login-code.png'}, look, {'wait': 2300}, look, {'shot': 'login-scanned.png'}, {'wait': 4300}, look, {'shot': 'signed-in.png'},
    {'move': 'account', 'wait': 1500}, look, {'shot': 'card.png'}, {'click': 'accountSwitch', 'wait': 700}, {'shot': 'card-manage.png'}, idle, look,
    {'move': 'messages', 'wait': 700}, {'shot': 'messages.png'}, idle,
    {'click': 'favorites', 'wait': 1500}, look, {'shot': 'favorites.png'}, {'move': 'favoritesBody'}, *[{'wheel': -1200, 'wait': 250}] * 4, {'click': 'favoritesMore', 'wait': 900}, look, {'click': 'folder-1', 'wait': 700}, look, {'click': 'favoritesClose', 'wait': 400},
    {'move': 'account', 'wait': 700}, {'click': 'accountSwitch', 'wait': 500}, {'click': 'accountAdd', 'wait': 2600}, look, {'shot': 'login-expired.png'}, {'click': 'loginAgain', 'wait': 5200}, look, idle])
code = qr.scan(work / 'login-code.png', spots['loginCode'])
assert code == f'https://account.bilibili.com/h5/account-h5/auth/scan-web?navhide=1&callback=close&qrcode_key={0:032d}&from=', code
fresh, opened, scanned, inside, card, away, fav, more, empty, expired, added = got
assert not fresh['signedIn'] and not fresh['stage'] and not fresh['loginOpen']
assert opened['loginOpen'] and opened['stage'] == 'waiting', opened
assert scanned['stage'] == 'scanned', scanned
assert inside['signedIn'] and inside['name'] == '测试甲' and not inside['loginOpen'] and inside['toast'] == '登录成功', inside
assert inside['unread'] == 120 + 4 + 2, inside['unread']
assert card['cardOpen'] and not away['cardOpen']
assert fav['folders'] == 2 and fav['favorites'] == 20 and more['favorites'] == 23 and empty['favorites'] == 0 and '还没有视频' in empty['note'], (fav, more, empty)
assert expired['stage'] == 'expired', expired
assert added['saved'] == 2 and added['name'] == '测试甲' and '保持不变' in added['toast'], added

# ---- 存盘的东西里不能有明文
disk = (work / 'accounts.json').read_text('utf-8')
assert 'SESSDATA' not in disk and not any(p['secret'] in disk for p in people.values()), '登录资料没有加密'
assert json.loads(disk)['active'] == '1001' and len(json.loads(disk)['accounts']) == 2

# ---- 重新打开：还在；切换、退出
got, _ = play('second', [size, look, {'move': 'account', 'wait': 900}, {'click': 'accountSwitch', 'wait': 500}, {'click': 'account-1002', 'wait': 1200}, look, {'shot': 'switched.png'}, {'click': 'accountLeave', 'wait': 900}, look, {'shot': 'signed-out.png'}])
kept, other, out = got
assert kept['signedIn'] and kept['name'] == '测试甲' and kept['saved'] == 2, kept
assert kept['unread'] == 126, '重新打开以后没有向服务器核对'
assert other['name'] == people['1002']['name'] and other['unread'] == 0 and '已切换' in other['toast'], other
assert not out['signedIn'] and out['saved'] == 1, out
disk = json.loads((work / 'accounts.json').read_text('utf-8')); assert disk['active'] == '' and [a['mid'] for a in disk['accounts']] == ['1001'], disk

# ---- 登录失效、B站没给二维码、关掉窗口就不再问
disk['active'] = '1001'; (work / 'accounts.json').write_text(json.dumps(disk), 'utf-8'); dead.add('1001')
got, _ = play('third', [size, look, {'click': 'account', 'wait': 1000}, look, {'click': 'loginClose', 'wait': 600}, look, {'wait': 2500}, {'click': 'account', 'wait': 900}, look, {'shot': 'login-error.png'}, {'click': [300, 700], 'wait': 500}, look])
gone, again, closed, failed, shut = got
assert not gone['signedIn'] and gone['saved'] == 1, gone
assert again['stage'] == 'waiting' and not closed['stage'] and not closed['loginOpen'], (again, closed)
assert keys[3] <= 1, '窗口关了还在问扫没扫'
assert failed['stage'] == 'error' and not shut['loginOpen'], (failed, shut)
assert json.loads((work / 'accounts.json').read_text('utf-8'))['accounts'][0]['expired'] is True
assert not trouble, sorted(set(trouble))
print('通过：扫码、过期、加账号、切换、退出、失效、收藏夹、未读，共', len(seen), '次请求')
