"""密码登录和短信登录的自动测试。用法：python tests/signin.py [exe] [password|sms|risk|kinds]，不写就全测。
验证框是真的 WebView2，里面的极验换成假的；密码用临时造的公钥加密，再用私钥解开核对。不联网，不碰真账号。"""
import json, sys
from PIL import Image
import fake
from fake import doors, play, seen, trouble, work

look = {'call': 'loginState', 'print': True}; who = {'call': 'report', 'print': True}; start = {'size': [1178, 806], 'wait': 500}
click = lambda to, wait=300: {'click': to, 'wait': wait}
fill = lambda text: {'type': text, 'wait': 150}
run = lambda js, wait=1200: {'call': 'loginRun', 'arg': js, 'wait': wait}
shot = lambda name: {'shot': f'{name}.png'}
web = lambda name: {'call': 'loginPhoto', 'arg': str(work / f'{name}.png').replace('\\', '/'), 'wait': 900}
key = lambda k, wait=300: {'key': k, 'wait': wait}
ESC, TAB, ENTER = 0x01000000, 0x01000001, 0x01000004
OPEN = 7000  # 等验证框开出来。平时一两秒，电脑忙的时候慢
SECRET = '对的密码 +&=%'
fake.plays = [[86101]] * 20


def password():
    got, _ = play('password', [start, click('account', 900), look, shot('code'), click('loginWay-1', 700), look, shot('empty'), click('loginName'), fill('ce shi'), key(TAB), fill('错的'), shot('typed'), click('loginPeek', 400), look, shot('peek'), click('loginPeek'),
        click('loginGo', 500), shot('opening'), {'wait': OPEN}, look, shot('puzzle'), run('document.visibilityState', 300), web('puzzle-web'), run('shut()'), look, click('loginGo', OPEN), run('solve()', 1500), look, shot('wrong'),
        key(0x01000003), key(0x01000003), look, fill(SECRET), key(ENTER, OPEN), click('loginBack', 600), look, key(ESC, 500), look, who,
        click('account', 900), click('loginWay-1', 600), look, click('loginSecret'), fill(SECRET), click('loginGo', OPEN), run('solve()', 2500), look, who])
    first, form, peek, puzzle, shut, wrong, erased, back, closed, _, again, done, me = got
    assert first['way'] == 0 and first['stage'] == 'waiting' and form['way'] == 1 and form['stage'] == 'form' and form['rail'] == -360, (first, form)
    assert peek['name'] == 'ceshi' and peek['secret'] == 2 and peek['peeking'], peek
    assert puzzle['checking'] and puzzle['shown'] and puzzle['tall'] == 540, puzzle
    assert not shut['checking'] and not shut['busy'] and not shut['note'] and shut['secret'] == 2, shut
    assert wrong['note'] == '账号或密码错误' and not wrong['busy'] and wrong['tall'] == 392, wrong
    assert erased['secret'] == 0 and not erased['note'], erased
    assert not back['checking'] and back['open'] and back['secret'] == len(SECRET), back
    assert not closed['open'] and closed['secret'] == 0 and not closed['stage'], closed
    assert again['name'] == 'ceshi' and again['secret'] == 0, again
    assert not done['open'] and me['signedIn'] and me['name'] == '测试甲' and me['toast'] == '登录成功', (done, me)
    assert [d[1]['plain'] for d in doors] == ['hash0123错的', 'hash0123' + SECRET] and all(d[1]['username'] == 'ceshi' for d in doors), doors
    disk = (work / 'accounts.json').read_text('utf-8'); logs = (work / 'password.log').read_text('utf-8').replace(json.dumps(SECRET), '')
    assert '密码 +' not in disk and 'SESSDATA' not in disk and SECRET not in logs, '密码或登录资料露出来了'
    # 网页真的画出来了：有一回它以为自己没露面，框是空白的
    assert 'page: "visible"' in logs and len(set(Image.open(work / 'puzzle-web.png').convert('L').getextrema())) == 2, '验证框是空白的'
    print('密码登录通过：填写、看密码、验证框、关掉、密码错误、返回、登录、不留明文')


def sms():
    got, _ = play('sms', [start, click('account', 900), click('loginWay-2', 900), look, shot('empty'), click('loginGoCode'), look, click('loginPhone'), fill('138-0013 80'), look, click('loginSend', 500), look, fill('00'), click('loginRegion', 600), look, shot('regions'),
        {'move': 'loginRegions'}, {'wheel': -2400, 'wait': 400}, shot('regions-far'), *[{'wheel': 2400, 'wait': 200}] * 4, {'wait': 500}, click('loginRegion-1', 500), look, click('loginRegion', 500), click('loginRegion-0', 500), look,
        click('loginSend', OPEN), look, run('solve()', 1500), look, shot('sent'), fill('00000x1'), look, click('loginGoCode', 1200), look, shot('wrong'), click('loginWay-1', 500), click('loginWay-2', 500), look,
        click('loginDigits'), *[key(0x01000003, 60)] * 6, fill('123456'), key(ENTER, 2500), look, who])
    empty, none, short, held, picking, region, home, puzzle, sent, digits, wrong, kept, done, me = got
    assert empty['way'] == 2 and empty['regions'] == 240 and empty['region'] == '86' and none['stage'] == 'form', (empty, none)
    assert short['phone'] == '138001380' and not held['busy'], (short, held)
    assert picking['picking'] and region['region'] == '852' and not region['picking'] and home['region'] == '86', (picking, region, home)
    assert puzzle['shown'], puzzle
    assert sent['sent'] and 50 < sent['wait'] <= 60 and '5分钟' in sent['note'] and not sent['busy'], sent
    assert digits['digits'] == '000001' and wrong['note'] == '请输入正确的短信验证码' and not wrong['busy'], (digits, wrong)
    assert kept['sent'] and kept['wait'] > 30, kept
    assert not done['open'] and me['signedIn'] and me['name'].startswith('一个名字'), (done, me)
    assert [d[0] for d in doors] == ['sms/send', 'login/sms', 'login/sms'] and doors[0][1]['tel'] == '13800138000' and doors[0][1]['cid'] == '86', doors
    print('短信登录通过：地区、手机号、发送、倒计时、验证码错误、来回切换、登录')


# 密码对了还要验证手机；登录期间不许跑到外面的网站；加第二个账号，当前账号不变
def risk():
    got, _ = play('risk', [start, click('account', 900), click('loginWay-1', 600), click('loginName'), fill('risky'), key(TAB), fill(SECRET), key(ENTER, OPEN), run('solve()', OPEN + 1000), look, shot('risk'), web('risk-web'), click([300, 500], 500), look,
        run('document.getElementById("out").click()', 900), look, web('risk-still'), run('document.getElementById("go").click()', 3500), look, who,
        {'move': 'account', 'wait': 900}, click('accountSwitch', 500), click('accountAdd', 1200), click('loginWay-2', 700), shot('adding'), click('loginPhone'), fill('13800138000'), key(ENTER, OPEN), run('solve()', 1500), fill('123456'), key(ENTER, 2500), who])
    phone, still, out, done, me, two = got
    assert phone['checking'] and phone['shown'] and '风险' in phone['said'], phone
    assert still['open'] and still['checking'], '点到外面把验证关掉了'
    assert out['checking'] and out['shown'], out
    assert not done['open'] and me['signedIn'] and me['name'] == '测试甲', (done, me)
    assert two['saved'] == 2 and two['name'] == '测试甲' and '保持不变' in two['toast'], two
    print('手机验证通过：B站的验证页、不跳到外面、登录、加第二个账号')


# 另外两种验证、验证出错、接口出错、当前地区不支持
def kinds():
    enter = [start, click('account', 900), click('loginWay-1', 600), click('loginName'), fill('abroad'), key(TAB), fill(SECRET), key(ENTER, OPEN)]
    fake.captcha = 'geetest4'; (four, no), _ = play('four', [*enter, look, run('solve()', 1500), look])
    assert four['shown'] and no['note'] == '当前账号暂不支持在本版本登录', (four, no)
    fake.captcha = 'img'; (words, wrong), _ = play('words', [*enter, look, web('words-web'), run('document.querySelector("input").value="ab12";document.querySelector("button").click()', 1500), look])
    assert words['shown'] and wrong['note'] == '当前账号暂不支持在本版本登录', (words, wrong)
    fake.captcha = 'geetest'; (fell, dark), _ = play('fall', [{'call': 'setPref', 'arg': ['theme', 'dark'], 'wait': 300}, *enter, run('fall()', 900), look, shot('dark'), click('loginGo', OPEN), web('dark-web'), look])
    assert fell['note'] == '网络不给力' and not fell['busy'] and dark['shown'], (fell, dark)
    # 电脑版的手机验证页很宽，卡片放大、整页缩小，不能切掉
    wide = [s if s.get('type') != 'abroad' else fill('riskypc') for s in enter]
    (big, small), _ = play('wide', [{'call': 'setPref', 'arg': ['theme', 'light'], 'wait': 300}, *wide, run('solve()', OPEN + 1000), look, run('document.getElementById("wide").textContent', 300), web('wide-web'), click('loginBack', 700), look])
    said = [l for l in (work / 'wide.log').read_text('utf-8').splitlines() if l.startswith('page: "')][-1]
    assert big['shown'] and big['wide'] > 800 and abs(int(said.split('"')[1].split()[0]) - 1106) < 4 and 'false' in said, (big, said)
    assert small['wide'] == 360 and small['tall'] == 392 and not small['checking'], small
    fake.captcha = 'none'; (none,), _ = play('none', [*enter, look]); assert none['note'] == '请求被拦截' and not none['busy'] and not none['checking'], none
    print('其他情况通过：第四代验证、图片验证码、验证出错、接口出错、地区不支持、深色、电脑版验证页')


parts = dict(password=password, sms=sms, risk=risk, kinds=kinds)
for name in sys.argv[2:] or parts: parts[name](); doors.clear()
assert not trouble, sorted(set(trouble))
