"""自动测试共用的假 B站：在本机回答登录、资料、首页推荐这些接口。不联网，不碰真账号。
测试脚本改 fake 里的变量来安排剧情，再用 play() 照步骤操作窗口。需要 PIL。"""
import base64, datetime, gzip, hashlib, html, http.server, io, json, math, os, pathlib, re, shutil, struct, subprocess, sys, tempfile, threading, time, urllib.parse
from PIL import Image, ImageDraw
root = pathlib.Path(__file__).resolve().parents[1]
exe = pathlib.Path(sys.argv[1]) if len(sys.argv) > 1 else root / 'dist/Bili-Space.exe'
work = pathlib.Path(os.environ.get('BILI_SMOKE_DIR') or tempfile.mkdtemp()); work.mkdir(exist_ok=True)
for name in ('accounts.json', 'prefs.json', 'feed.json', 'searches.json', 'wallpaper.jpg'): (work / name).unlink(missing_ok=True)

people = {'1001': dict(name='测试甲', level=6, vip=True, secret='jia%2Csecret%2A1'), '1002': dict(name='一个名字特别特别特别长的测试乙', level=2, vip=False, secret='yi-secret')}
IMG, SUB = '7cd084941338484aae1ad9425b84077c', '4932caff0ff746eab6f01bf08b70ac45'
keys, seen, trouble, dead = [], [], [], set()
plays = [[('in', '1001')]]


posts, pages, down = [], {}, False
powered = []  # UP 主能不能充电
special = []  # 有没有单独存放的高级弹幕
tags, topped, noted = {501: '画画的'}, [], {}  # 关注分组、置顶视频、自己的笔记
sited = []  # 软件里开过的网页：地址和带过去的 Cookie
# 视频页：resume 是上次看到第几秒；broken 是打不开的线路；related 是推荐里的视频编号
resume, broken, ended = 0, set(), []
# shaded 有没有防挡遮罩；uploads 收到的图
shaded, uploads = False, []


# 遮罩文件：左半边是人（空的），右半边是背景（黑的）。两段，每段 20 秒，每 0.2 秒一帧
def webmask():
    svg = lambda t: b'data:image/svg+xml;base64,' + base64.b64encode(b'<svg xmlns="http://www.w3.org/2000/svg" width="320px" height="180px" viewBox="0 0 320 180"><path fill="#000000" d="M160 0h160v180h-160z"/></svg>')
    parts = [gzip.compress(b''.join(struct.pack('>iq', len(svg(t)), t) + svg(t) for t in range(a, a + 20000, 200))) for a in (0, 20000)]
    at = 16 + 16 * 3; head = b'MASK' + struct.pack('>i', 1) + b'\x02\0\0\0' + struct.pack('>i', 3)
    for a, p in zip((0, 20000), parts): head += struct.pack('>qq', a, at); at += len(p)
    return head + struct.pack('>qq', 40000, at) + b''.join(parts)


def number(n):
    out = b''
    while n > 127: out += bytes([n & 127 | 128]); n >>= 7
    return out + bytes([n])


# 一条评论。n 决定内容：表情、@、时间、长文、图片、回复各有几条
def remark(n, text=None, mid=None, root=0, parent=0, mode='3'):
    host = f'http://127.0.0.1:{server.server_port}/pic/'
    member = dict(mid=str(mid or 50 + n % 7), uname=f'网友{mid or 50 + n % 7}', avatar=host + 'face-r.png', level_info=dict(current_level=n % 7), is_senior_member=n % 5 == 0 and 1 or 0, pendant={}, official_verify=dict(type=-1), vip=dict(vipStatus=n % 2, vipType=2))
    content = dict(message=text or f'第 {n} 条评论', max_line=6)
    if not text and not root:
        if n % 10 == 0: content = dict(message='看 00:30 这里[表情1]，问 @小明 去 https://www.bilibili.com/video/BV1000000002 <b>不是标签</b>', max_line=6, emote={'[表情1]': dict(url=host + 'cover-e1.png', meta=dict(size=1))}, at_name_to_mid={'小明': 77})
        if n % 10 == 2: content['message'] = '\n'.join(f'很长的第 {i} 行' for i in range(12))
        if n % 10 == 3: content.update(message='大表情[大表情]下面有图', emote={'[大表情]': dict(url=host + 'cover-big.png', meta=dict(size=2))})
        if n % 10 == 3: content['pictures'] = [dict(img_src=host + f'cover-p{i}.png', img_width=1600, img_height=900) for i in range(3)]
    kids = [] if root or n % 10 > 1 else family(n, range(3))
    return dict(rpid=n, rpid_str=str(n), mid=int(member['mid']), root_str=str(root), parent_str=str(parent), root=root, parent=parent, like=n % 40, action=0, ctime=int(time.time()) - n % 9 * 4000 - 30, rcount=23 if kids else 0, member=member, content=content, replies=kids, reply_control={}, card_label=[dict(text_content='UP主觉得很赞')] if n % 10 == 1 else [])


# 楼中楼：第 2 条回复第 1 条，第 3 条回复第 2 条，其余都回复楼主
def family(root, which): return [remark(root * 1000 + i, f'第 {i} 条回复', 60 + i, root, root * 1000 + i - 1 if i in (1, 2) else root) for i in which]


# 弹幕接口用的 protobuf
def danmaku(items, first=1):
    out = b''
    for i, (at, mode, color, text) in enumerate(items):
        body = b'\x08' + number(i + first) + b'\x10' + number(int(at * 1000)) + b'\x18' + number(mode) + b'\x20' + number(25) + b'\x28' + number(color) + b'\x3a' + number(len(text.encode())) + text.encode()
        out += b'\x0a' + number(len(body)) + body
    return out


# 不同清晰度用不同颜色，截图就能看出放的是哪个
def films():
    for name, color, size in (('80', '0xd02020', '1280x720'), ('32', '0x2040d0', '852x480')):
        if not (work / f'{name}.m4s').exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', f'color=c={color}:s={size}:r=30:d=40', '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-g', '30', '-movflags', '+faststart', '-f', 'mp4', str(work / f'{name}.m4s')], check=True)
    if not (work / 'a.m4s').exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'sine=frequency=330:duration=40', '-c:a', 'aac', '-f', 'mp4', str(work / 'a.m4s')], check=True)
movie = work / 'clip.mp4'
# 礼物特效：左边 720 宽是颜色，右上角 360x640 是透明度。左半边不透明的绿，右半边全透明。开头 0.4 秒是空的，和真的一样：停在第一帧就什么都看不到
def flash():
    if not (work / 'fx.mp4').exists(): subprocess.run(['ffmpeg', '-v', 'error', '-y', '-f', 'lavfi', '-i', 'color=c=black:s=1088x1280:r=30:d=2', '-vf', "drawbox=0:0:360:1280:0x00ff00:fill:enable='gt(t,.4)',drawbox=724:0:180:640:white:fill:enable='gt(t,.4)'", '-pix_fmt', 'yuv420p', '-c:v', 'libx264', '-movflags', '+faststart', str(work / 'fx.mp4')], check=True)


def bv(n): return 'BV1' + format(n, '09d')


# 推荐里的第 n 个：每 12 个里有两个广告、一个直播；第 5 个是关注的人
def video(n, host):
    k = n % 12
    if k in (3, 9): return dict(goto='ad', id=n, bvid='', title='广告', owner=None, stat=None, business_info={})
    if k == 11: return dict(goto='live', id=n, bvid='', title='推荐里的直播', pic=host + f'cover-{n}.png', owner=dict(mid=9, name='主播乙'), is_followed=0, room_info=dict(room_id=900 + n, area=dict(area_name='雀魂麻将'), watched_show=dict(text_small='1887')))
    return dict(goto='av', id=10000 + n, bvid=bv(n), cid=404 if k == 5 else 20000 + n, title=f'GPT-6.3 第{n}个视频，标题长一点才会折成两行，看标点会不会跑到行首' if n % 3 else f'短标题 {n}', pic=host + f'cover-{n}.png', duration=30 + n * 40, pubdate=int(time.time()) - n * 5000,
                owner=dict(mid=n + 1, name=f'UP 主 {n}'), stat=dict(view=n * 3000 + 724, danmaku=n * 7), is_followed=int(k == 4), rcmd_reason=dict(reason_type=3, content='2万点赞') if k == 6 else dict(reason_type=0), track_id='t')


def art(kind):
    w, h = {'face': (240, 240), 'banner': (1280, 200), 'cover': (640, 400), 'frame': (300, 300)}[kind.split('-')[0]]
    im = Image.new('RGBA', (w, h), (0, 0, 0, 0)); d = ImageDraw.Draw(im); tone = sum(map(ord, kind)) * 37 % 255
    if kind.startswith('frame'): d.ellipse((12, 12, w - 12, h - 12), outline=(255, 190, 60, 255), width=20)
    else:
        for x in range(w): d.line((x, 0, x, h), fill=(tone, x * 200 // w + 30, 255 - tone, 255))
        d.ellipse((w // 2 - h // 4, h // 4, w // 2 + h // 4, h * 3 // 4), fill=(255, 255, 255, 255))
    out = io.BytesIO(); im.save(out, 'PNG'); return out.getvalue()


# ---- 密码和短信登录。captcha 是给哪种验证；doors 记下收到的每次登录。公钥是临时造的，私钥留着核对密码有没有加密对
captcha, doors = 'geetest', []
# b23.tv 的短链接各指向哪
shorts = {}


def prime(bits):
    import random
    while True:
        n = random.getrandbits(bits) | 1 | 3 << bits - 2
        if all(n % p for p in (3, 5, 7, 11, 13, 17, 19, 23, 29, 31, 37)) and all(pow(a, n - 1, n) == 1 for a in (2, 3, 5, 7)) and n % 65537 != 1: return n


def lockpair():
    p, q = prime(512), prime(512); n = p * q
    tlv = lambda tag, body: bytes([tag]) + (bytes([len(body)]) if len(body) < 128 else b'\x81' + bytes([len(body)]) if len(body) < 256 else b'\x82' + struct.pack('>H', len(body))) + body
    whole = lambda v: tlv(2, v.to_bytes(v.bit_length() // 8 + 1, 'big'))
    der = tlv(0x30, tlv(0x30, bytes.fromhex('06092a864886f70d0101010500')) + tlv(3, b'\0' + tlv(0x30, whole(n) + whole(65537))))
    text = base64.b64encode(der).decode()
    return '-----BEGIN PUBLIC KEY-----\n' + '\n'.join(text[i:i + 64] for i in range(0, len(text), 64)) + '\n-----END PUBLIC KEY-----\n', n, pow(65537, -1, (p - 1) * (q - 1))
lock = None


def opened(text):
    raw = pow(int.from_bytes(base64.b64decode(text), 'big'), lock[2], lock[1]).to_bytes(128, 'big'); assert raw[:2] == b'\0\2', '不是 PKCS#1 v1.5'
    return raw[raw.index(b'\0', 2) + 1:].decode()


def badge(mid): return [f'SESSDATA={people[mid]["secret"]}; Path=/; HttpOnly; Expires=Fri, 01 Jan 2038 00:00:00 GMT', f'DedeUserID={mid}; Path=/; Expires=Fri, 01 Jan 2038 00:00:00 GMT', 'bili_jct=abc; Path=/']


# 假的极验脚本：solve() 当作拼好了，shut() 当作用户关掉
GEE = '''const made=v=>{const on={},o={onReady:f=>(on.r=f,setTimeout(f,50),o),onSuccess:f=>(on.s=f,o),onClose:f=>(on.c=f,o),onError:f=>(on.e=f,o),getValidate:()=>v,
verify(){document.body.insertAdjacentHTML('beforeend','<div id=puzzle style="margin:40px auto;width:300px;height:260px;border-radius:16px;background:#8883">拼图</div>')},showCaptcha(){o.verify()}};window.solve=()=>on.s();window.shut=()=>on.c();window.fall=()=>on.e({msg:'网络不给力'});return o};
window.initGeetest=(c,f)=>f(made({geetest_validate:'v+/='+c.gt,geetest_seccode:'s|jordan',geetest_challenge:c.challenge}));window.initGeetest4=(c,f)=>f(made({lot_number:'lot',captcha_output:'out+/=',pass_token:'pass',gen_time:'170'}))'''


def door(path, form, host):
    doors.append((path.rsplit('/', 2)[-2] + '/' + path.rsplit('/', 1)[-1], form)); extra = []
    if form.get('source') != 'main_web' or not form.get('go_url'): trouble.append('登录少了 source 或 go_url')
    if 'csrf' in form: trouble.append('没登录就带了校验码')
    if not path.endswith('/login/sms') and not (form.get('token') == 'tok' and (form.get('validate') == 'v+/=gt' and form.get('seccode') == 's|jordan' and form.get('challenge') == 'ch' or form.get('captcha_output') == 'out+/=' and form.get('lot_number') == 'lot' or form.get('captcha') == 'ab12')): trouble.append(f'验证结果没带对 {form}')
    fine = lambda **more: dict(code=0, message='0', data=dict(dict(status=0, message='', url='https://passport.bilibili.com/x', refresh_token='r', timestamp=1), **more))
    if path.endswith('/sms/send'): body = dict(code=0, data=dict(captcha_key='key-1')) if form['tel'] != '13900000000' else dict(code=1003, message='短信发送次数已达上限')
    elif path.endswith('/login/sms'):
        good = form.get('code') == '123456' and form.get('captcha_key') == 'key-1'; body = fine(is_new=False) if good else dict(code=1006, message='请输入正确的短信验证码'); extra = badge('1002') if good else []
    else:
        form['plain'] = opened(form.pop('password'))
        if form['plain'] != 'hash0123对的密码 +&=%': body = dict(code=-629, message='账号或密码错误')
        elif form['username'].startswith('risky'): body = fine(status=2, message='本次登录环境存在风险, 需使用手机号进行验证或绑定', url=host.replace('/pic/', ('/pc' if form['username'] == 'riskypc' else '') + '/risk?tmp_token=t&source=risk'))
        elif form['username'] == 'abroad': body = dict(code=48007, message='x')
        else: body = fine(); extra = badge('1001')
    return body, extra


# 解开软件用 Windows 加密存的东西（只有同一个用户能解）
def unseal(sealed):
    import ctypes, ctypes.wintypes
    class Blob(ctypes.Structure): _fields_ = [('size', ctypes.wintypes.DWORD), ('data', ctypes.POINTER(ctypes.c_char))]
    raw = base64.b64decode(sealed); out = Blob()
    assert ctypes.windll.crypt32.CryptUnprotectData(ctypes.byref(Blob(len(raw), ctypes.create_string_buffer(raw, len(raw)))), None, None, None, None, 1, ctypes.byref(out))
    return ctypes.string_at(out.data, out.size)


# ---- 软件更新。manifests 是每次检查依次给的 (网站, 备用) 两份清单，None 是连不上；setup 是安装包；cuts 是下到第几个字节断开
manifests, setups, cuts, ranges = [], {}, [], []
owned = []  # 重制版专用的那份清单，空的就是没有
told = []  # 公告
# 视频里另外的弹幕：(第几秒, 模式, 颜色, 正文)
scripts = []
# 直播间第几条弹幕时另外发什么
fireworks = {}
# 取消拉黑的人；收到的反馈；接下来几次反馈要回的状态码
freed, notes, answers = set(), [], []


# ---- 几个放视频的节点。stock 是文件；saving 不空时播放地址都给它；nodes 每个节点的脾气：
# speed 每秒几字节，refuse 前几次回 403（-1 一直拒），cut 每次发到第几个字节就断，wrong 范围给错，whole 不理范围直接回 200，delay 先愣几秒
stock, saving, nodes, traffic, probes = {}, {}, {}, {}, {}
crowd = dict(now=0, most=0); crowd_lock = threading.Lock()


def node(self, path):
    _, _, who, name = path.split('/'); mood = nodes.setdefault(who, {}); body = stock[name]; asked_ = self.headers.get('Range') or ''
    log = traffic.setdefault(who, dict(hits=0, bytes=0)); log['hits'] += 1
    if self.headers.get('Cookie'): trouble.append('下载带了 Cookie')
    if self.headers.get('Referer') != 'https://www.bilibili.com/': trouble.append('下载没带来路')
    # 退回去只用一条线路时是 libmpv 自己去取，它的写法不一样
    if self.headers.get('Accept-Encoding') == 'identity' and not re.fullmatch(r'bytes=\d+-\d+', asked_): trouble.append(f'范围没写全 {asked_}')
    with crowd_lock: crowd['now'] += 1; crowd['most'] = max(crowd['most'], crowd['now'])
    try:
        time.sleep(mood.get('delay', 0))
        if mood.get('refuse', 0):
            mood['refuse'] -= mood['refuse'] > 0; self.send_response(403); self.send_header('Content-Length', '0'); return self.end_headers()
        a, b = map(int, asked_[6:].split('-')); b = min(b, len(body) - 1); part = body if mood.get('whole') else body[a:b + 1]
        self.send_response(200 if mood.get('whole') else 206); self.send_header('Content-Length', str(len(part)))
        if not mood.get('whole'): self.send_header('Content-Range', f'bytes {a + 1000 * bool(mood.get("wrong"))}-{b}/{len(body)}')
        self.end_headers(); stop = min(len(part), mood.get('cut', len(part))); speed = mood.get('speed', 0); step = max(4096, min(65536, speed // 20)) if speed else 1 << 20
        for i in range(0, stop, step):
            piece = part[i:min(i + step, stop)]; self.wfile.write(piece); log['bytes'] += len(piece)
            if speed: time.sleep(len(piece) / speed)
        if stop < len(part): self.close_connection = True; self.connection.close()
    except (OSError, ValueError): self.close_connection = True
    finally:
        with crowd_lock: crowd['now'] -= 1


# ---- 搜索。asked 记下每次要的是什么
asked = []
# 换掉弹幕，里面是（第几秒，内容）；captioned 打开就有字幕，两种
scary = []
fresh = []
# 直播：钱包、包裹里剩几个、戴着哪块粉丝牌
purse, sack, worn = [50000], [3], [0]
# 问过播放地址的视频
played = []
captioned = False
wordy = []
# 测主页时打开，主页要的接口都由 den 回答；平时关着，顶栏那几个测试要用简单的
split = False
spacing = False
# 第一次嫌太快、第二次给
hasty = []
def finding(path, q, host, who):
    word = q['keyword']; asked.append(q); hit = f'<em class="keyword">{html.escape(word)}</em>'
    if not q.get('w_rid'): trouble.append('搜索没有签名')
    kind = 'all' if path.endswith('all/v2') else q['search_type']; at = int(q.get('dynamic_offset') or 0) or (int(q['page']) - 1) * int(q['page_size']); size = int(q['page_size'])
    if word == '出错': return -400, None
    if word == '验证' and kind != 'all': return 0, dict(v_voucher='voucher_x')
    none = word == '没有这个'; total = 0 if none else 1000 if word != '少' else 7; now = int(time.time())
    def film(n, mark=True): return dict(type='video', aid=10000 + n, bvid=bv(n), title=f'第 {n} 个{hit if mark else word}结果 &amp; &lt;b&gt;，标题长一点看看怎么折行和省略', author=f'UP 主 {n}', mid=n, pic=host + f'cover-{n}.png', play=12345 * n, video_review=7 * n, danmaku=7 * n, duration=f'{n % 90}:{n % 60}', pubdate=now - n * 40000)
    def user(n): return dict(type='bili_user', mid=5000 + n, uname=f'用户 {n}', usign='个性签名', fans=21045219 - n, videos=770, upic=host + f'face-u{n}.png', level=n % 7, is_senior_member=int(n % 7 == 6), is_live=int(n == 3), room_id=9, official_verify=dict(type=(1, 0, 127)[n % 3], desc='官方账号' if n % 3 < 2 else ''), res=[film(100 + n * 10 + i, False) for i in range(8)] if n != 5 else [])
    def show(n, grid=False): return dict(type='media_ft', title=f'{hit}：第 {n} 部', cover=host + f'cover-m{n}.png', season_type_name='番剧' if grid else '电影', styles='动作/奇幻/冒险', cv='甲 / 乙 / 丙', desc='为了让简介够长要写很多字。' * 12, url='https://www.bilibili.com/bangumi/play/ss1', goto_url='https://www.bilibili.com/bangumi/play/ss1', media_score=dict(score=9.6, user_count=2572), is_selection=1, ep_size=30 if grid else 3, selection_style='grid' if grid else 'horizontal', eps=[dict(title=f'PV{i} 预告', index_title=str(i), url=f'https://www.bilibili.com/bangumi/play/ep{i}') for i in range(1, 31 if grid else 4)])
    def host_(n): return dict(type='live_user', uid=6000 + n, uname=f'{hit}主播 {n}', uface=host + f'face-h{n}.png', cate_name='原神', attentions=116380, tags='代肝,至冬,全图,探索,很长很长的一个标签放不下', is_live=n % 2 == 0, live_status=int(n % 2 == 0), roomid=700 + n)
    def room(n): return dict(type='live_room', roomid=800 + n, title=f'第 {n} 间{hit}', user_cover=host + f'cover-r{n}.png', uname=f'主播 {n}', online=100 + n, watched_show=dict(num=3000 + n))
    def text(n): return dict(type='article', id=n, title=f'第 {n} 篇{hit}', image_urls=[host + f'cover-a{n}.png'], category_name='手机游戏', like=999, reply=18, desc='这是摘要，要长一点才能看出两行以后怎么省略。' * 4, author=f'作者 {n}', mid=n, pub_time=1717248600)
    take = lambda make: [] if none else [make(n) for n in range(at, min(at + size, total))]
    page = dict(page=int(q['page']), pagesize=size, numResults=total, numPages=math.ceil(total / size))
    if kind == 'all':
        first = page['page'] == 1 and not none and word != '少'
        return 0, dict(page, pageinfo={k: dict(numResults=v if not none else 0) for k, v in dict(video=1000, media_bangumi=0, media_ft=1, live_all=58, article=1000, bili_user=36).items()}, result=[
            dict(result_type='activity', data=[dict(title='活动标题', desc='现已上线', cover=host + 'cover-e1.png', url='https://www.bilibili.com/blackboard/1.html')] if first else []),
            dict(result_type='web_game', data=[dict(game_name='某游戏（PC版）', game_icon=host + 'cover-g1.png', summary='一句话简介', game_status=1, game_link='https://www.biligame.com/detail/?id=1', grade=5.9, comment_num=63644, platform='Android、PC', game_tags='角色扮演/冒险', official_account=5001)] if first else []),
            dict(result_type='media_ft', data=[show(1)] if first and word == '影' else []), dict(result_type='bili_user', data=[user(1)] if first else []), dict(result_type='video', data=take(film))])
    if kind == 'live': return 0, dict(page, pageinfo=dict(live_user=dict(numResults=1000), live_room=dict(numResults=total)), result=dict(live_user=[host_(n) for n in range(6)], live_room=take(room)))
    return 0, dict(page, result=take(dict(video=film, media_ft=show, media_bangumi=lambda n: show(n, True), live_user=host_, article=text, bili_user=user)[kind]))


# ---- 个人主页。7 是别人（公开收藏和追番），8 藏起了关注列表，9 没有内容，404 没这个人，403 的投稿要验证
def den(path, q, host, who):
    now = int(time.time()); mid = q.get('mid') or q.get('vmid') or q.get('up_mid') or q.get('host_mid') or who or '0'; mine = who == mid; none = mid == '9'
    page = int(q.get('pn') or q.get('page_num') or q.get('page') or 1); size = int(q.get('ps') or q.get('page_size') or 20)
    def arc(n, **more): return dict(dict(aid=10000 + n, bvid=bv(n), title=f'第 {n} 个投稿，标题长一点看看两行以后怎么省略掉', pic=host + f'cover-{n}.png', duration=60 + n, pubdate=now - n * 90000, owner=dict(mid=20 + n, name=f'UP 主 {n}'), stat=dict(view=9876 * n, danmaku=33 * n), cid=20000 + n), **more)
    films = lambda a, b: [arc(n) for n in range(a, b)]
    if path == '/x/space/wbi/acc/info':
        if mid == '404': return -404, None
        if mid == '403': return -352, dict(v_voucher='x')
        return 0, dict(mid=int(mid), name='测试甲' if mine else f'空间主人 {mid}', sex='保密', face=host + f'face-{mid}.png', sign='个性签名 &amp; 换行', level=6, is_senior_member=1, birthday='01-01', tags=['标签一'], school=dict(name=''), is_followed=False, official=dict(role=0 if mine else 1, type=0, title='' if mine else '2025百大UP主、知名UP主'), vip=dict(type=2, status=1, label=dict(text='年度大会员', img_label_uri_hans_static='')), top_photo_v2=dict(l_img=host + 'banner-9.png', l_200h_img=host + 'banner-9.png'), live_room=dict(roomStatus=1, liveStatus=0, roomid=21, title='直播标题'), elec=dict(show_info=dict(show=True, total=54245, jump_url_web='https://member.bilibili.com/x')), pendant=dict(image=''), silence=0)
    if path == '/x/web-interface/card': return (-404, None) if mid == '404' else (0, dict(card=dict(mid=mid, name=f'空间主人 {mid}', face=host + f'face-{mid}.png', sign='名片里的签名', level_info=dict(current_level=5), official_verify=dict(type=-1), vip=dict(status=0)), space=dict(l_img=host + 'banner-9.png'), follower=123, archive_count=95))
    if path == '/x/relation/stat': return 0, dict(mid=int(mid), following=9, whisper=1, follower=int(mid) * 100 if mid != '7' else 20959963)
    if path == '/x/space/navnum': return 0, dict(video=0 if none else 95, bangumi=30, cinema=1, channel=dict(master=2, guest=0 if none else 2), favourite=dict(master=2, guest=2), opus=0 if none else 46, audio=0)
    if path == '/x/space/notice': return 0, '公告第一行\n第二行：很长很长很长很长很长很长很长很长'
    if path == '/x/space/setting': return 0, dict(privacy=dict(fav_video=int(mid in ('7', '1001')), bangumi=int(mid in ('7', '1001')), coins_video=0, likes_video=0, disable_following=0, disable_show_fans=1, user_info=1, played_game=0, comic=1, dress_up=1, close_space_medal=0, live_playback=1, lesson_video=0, charge_video=1, disable_show_school=1, only_show_wearing=0), index_order=[dict(id=i, name='') for i in (1, 2, 3, 4, 5, 6, 7, 8, 9, 10)])
    if path == '/x/space/wbi/acc/relation': return (0, dict(relation=dict(attribute=0), be_relation=dict(attribute=0))) if who else (-101, None)
    if path == '/x/space/masterpiece': return 0, [] if none else films(1, 4)
    if path == '/x/space/wbi/arc/search':
        if mid == '403': return -352, dict(v_voucher='x')
        if mid == '799' and not hasty: hasty.append(1); return -799, None
        total = 0 if none else 21 if q.get('keyword') else 95; at = (page - 1) * size; shift = dict(click=200, stow=300).get(q['order'], 0)
        return 0, dict(list=dict(vlist=[dict(aid=10000 + n, bvid=bv(n), title=(f'第 {n} 个<em class="keyword">{q["keyword"]}</em>' if q.get('keyword') else f'第 {n} 个投稿，标题长一点看看两行以后怎么省略掉'), pic=host + f'cover-{n}.png', length=f'{n % 90}:{n % 60}', created=now - n * 90000, play=9876 * n, video_review=33 * n, author='主人', mid=int(mid), is_union_video=int(n % 5 == 1), playback_position=40 if n % 4 == 2 else 0) for n in range(at + shift, min(at + size, total) + shift)]), page=dict(pn=page, ps=size, count=total))
    if path in ('/x/polymer/web-space/home/seasons_series', '/x/polymer/web-space/seasons_series_list'): return 0, dict(items_lists=dict(page=dict(total=2), seasons_list=[] if none else [dict(archives=films(30, 36), meta=dict(season_id=55, name='合集·实况', title='实况', total=70, ptime=now))], series_list=[] if none else [dict(archives=films(40, 46), meta=dict(series_id=66, name='旅行', total=13))]))
    if path == '/x/polymer/web-space/seasons_archives_list': a = 30 + (page - 1) * size; return 0, dict(archives=[arc(n) for n in range(a, min(a + size, 100))][::-1 if q['sort_reverse'] == 'true' else 1], meta=dict(name='合集·实况', title='实况', total=70, ptime=now - 9e4), page=dict(total=70))
    if path == '/x/series/series': return 0, dict(meta=dict(name='旅行', total=13, last_update_ts=now))
    if path == '/x/series/archives': return 0, dict(archives=films(40, 53), page=dict(total=13))
    if path == '/x/v3/fav/folder/created/list': return 0, dict(count=2, list=[dict(id=n, title=t, media_count=c, cover=host + f'cover-v{n}.png', attr=n % 2) for n, t, c in ((900, '默认收藏夹', 47), (901, '歌', 10))]) if mid in ('7', '1001') else {}
    if path == '/x/space/upstat': return 0, dict(likes=190000000, archive=dict(view=3640000000)) if who else {}
    if path == '/x/v3/fav/folder/created/list-all': return 0, dict(count=2, list=[dict(id=900, title='默认收藏夹', media_count=47, attr=0), dict(id=901, title='歌', media_count=10, attr=1)]) if mid in ('7', '1001') else None
    if path == '/x/v3/fav/resource/list':
        count = 10 if q['media_id'] == '901' else 3 if q.get('keyword') else 47
        return 0, dict(info=dict(title='歌' if q['media_id'] == '901' else '默认收藏夹', cover=host + 'cover-v900.png', media_count=10 if q['media_id'] == '901' else 47, cnt_info=dict(play=3), attr=int(q['media_id'] == '901')), medias=[dict(id=10000 + n, bvid=bv(n), title=f'收藏的 {n}' + ('（' + q['keyword'] + '）' if q.get('keyword') else ''), cover=host + f'cover-{n}.png', duration=60 + n, attr=9 if n == 2 else 0, upper=dict(mid=20 + n, name=f'UP 主 {n}'), cnt_info=dict(play=n * 999, danmaku=n), fav_time=now - n * 90000, pubtime=now, ugc=dict(first_cid=20000 + n)) for n in range((page - 1) * size, min(page * size, count))], has_more=page * size < count)
    if path == '/x/v3/fav/folder/collected/list': return 0, dict(count=1, list=[dict(id=70, title='别人的合集', media_count=5, type=21)])
    if path == '/x/space/fav/season/list': return 0, dict(info=dict(title='别人的合集', cover=host + 'cover-s.png', media_count=5, cnt_info=dict(play=100)), medias=[dict(id=1, bvid=bv(n), title=f'合集里的 {n}', cover=host + f'cover-{n}.png', duration=60, cnt_info=dict(play=1, danmaku=2), upper=dict(mid=3, name='丙'), pubtime=now) for n in range(5)])
    if path == '/x/space/bangumi/follow/list': return 0, dict(total=30 if q['type'] == '1' else 1, list=[dict(season_id=n, title=f'第 {n} 部番', cover=host + f'cover-b{n}.png', evaluate='简介要写长一点才能看出三行以后怎么省略。' * 5, badge='出品' if n % 2 else '', season_type_name='国创', areas=[dict(name='中国大陆')], new_ep=dict(index_show='全72话'), progress='看到第61话 1:01') for n in range((page - 1) * 24, min(page * 24, 30 if q['type'] == '1' else 1))])
    if path == '/x/space/coin/video': return (0, films(60, 72)) if mine else (53013, None)
    if path == '/x/space/like/video': return (0, dict(list=films(70, 82))) if mine else (53013, None)
    if path == '/x/polymer/web-dynamic/v1/opus/feed/space': k = int(q.get('offset') or 0); return 0, dict(items=[] if none else [dict(opus_id=str(n), content=f'第 {n} 篇图文' + '，字多一点' * (n % 5), stat=dict(like=str(n * 7)), **({} if n % 3 == 0 else dict(cover=dict(url=host + f'cover-o{n}.png', width=600, height=(400, 900, 600)[n % 3])))) for n in range(k, min(k + 20, 46))], offset=str(k + 20), has_more=k + 20 < 46)
    if path.startswith('/x/polymer/web-dynamic/v1/feed/space'):
        words = lambda t: [dict(type='RICH_TEXT_NODE_TYPE_TEXT', text=t), dict(type='RICH_TEXT_NODE_TYPE_AT', text='@小明', rid='300'), dict(type='RICH_TEXT_NODE_TYPE_EMOJI', text='[笑]', emoji=dict(icon_url=host + 'face-e.png', size=1))]
        def item(n, kind, dyn, **more): return dict(id_str=str(5000 + n), type='DYNAMIC_TYPE_' + kind, visible=True, basic=dict(comment_type=1, comment_id_str='1'), modules=dict(module_author=dict(mid=int(mid) if n < 900 else 300, name='主人' if n < 900 else '原作者', face=host + 'face-7.png', pub_time='12月19日', pub_action='投稿了视频' if kind == 'AV' else '', vip=dict(status=1, type=2), official_verify=dict(type=0), pendant=dict(), decorate=dict(card_url=host + 'face-d.png', fan=dict(num_str='019109', color='#fdc773'), jump_url='https://www.bilibili.com/h5/mall/x') if n == 2 else None), module_dynamic=dyn, module_stat=dict(forward=dict(count=2415), comment=dict(count=4406), like=dict(count=231028, status=False)), module_interaction=dict(items=[dict(type=1, desc=dict(text='x', rich_text_nodes=[dict(type='RICH_TEXT_NODE_TYPE_AT', text='网友：', rid='300'), dict(type='RICH_TEXT_NODE_TYPE_TEXT', text='热门评论写在这里 <b>')]))]) if n == 0 else None), **more)
        film = lambda n: dict(major=dict(type='MAJOR_TYPE_ARCHIVE', archive=dict(bvid=bv(n), aid=str(10000 + n), title=f'动态里的视频 {n}', desc='视频简介\n第二行', cover=host + f'cover-{n}.png', duration_text='46:22', badge=dict(text='投稿视频'), stat=dict(play='258.2万', danmaku='8576'))))
        draw = lambda n, k, t='', long=False: dict(major=dict(type='MAJOR_TYPE_OPUS', opus=dict(jump_url=f'//www.bilibili.com/opus/{n}', title=t, summary=dict(text='x', rich_text_nodes=words('一条图文动态，' * (60 if long else 2))), pics=[dict(url=host + f'cover-p{n}{i}.png', width=900, height=600) for i in range(k)])))
        word = q.get('keyword')
        first = [item(0, 'AV', film(1)), item(1, 'DRAW', draw(1, 1, '有标题的')), item(2, 'DRAW', draw(2, 4)), item(3, 'DRAW', draw(3, 12, '', True)), item(4, 'WORD', dict(draw(4, 0), additional=dict(type='ADDITIONAL_TYPE_RESERVE', reserve=dict(title='直播预约：回来玩', desc1=dict(text='11-21 18:00 直播'), desc2=dict(text='7205人预约'), button=dict(uncheck=dict(text='已结束', disable=1)))))), item(5, 'FORWARD', dict(desc=dict(rich_text_nodes=words('转发说两句'))), orig=item(905, 'AV', film(6))), item(6, 'FORWARD', dict(desc=dict(rich_text_nodes=words('转发没了的'))), orig=item(906, 'NONE', dict(major=dict(type='MAJOR_TYPE_NONE', none=dict(tips='源动态已被作者删除'))))), item(7, 'ARTICLE', dict(major=dict(type='MAJOR_TYPE_ARTICLE', article=dict(title='专栏标题', desc='专栏摘要', covers=[host + 'cover-z.png'], jump_url='//www.bilibili.com/read/cv1', label='1.2万阅读')))), item(8, 'LIVE_RCMD', dict(major=dict(type='MAJOR_TYPE_LIVE_RCMD', live_rcmd=dict(content=json.dumps(dict(live_play_info=dict(title='正在直播', cover=host + 'cover-l.png', area_name='单机', live_status=1, room_id=21)))))))]
        if word: return 0, dict(items=first[:3] if page == 1 else [], total=3)
        if none: return 0, dict(items=[], has_more=False, offset='')
        k = int(q.get('offset') or 0); return 0, dict(items=first if k == 0 else [item(20 + k + n, 'AV', film(20 + k + n)) for n in range(10)], offset=str(k + 10), has_more=k < 30)
    fellow = lambda n, a=0: dict(mid=6000 + n, uname=f'朋友 {n}', face=host + f'face-q{n}.png', sign='' if n % 3 == 0 else '签名写在这里，长一点看看省略', official_verify=dict(type=(-1, 0, 1)[n % 3]), vip=dict(vipStatus=n % 2, vipType=2), attribute=a)
    if path == '/x/relation/tags': return 0, [dict(tagid=-10, name='特别关注', count=1, tip=''), dict(tagid=0, name='默认分组', count=8, tip=''), *[dict(tagid=i, name=n, count=2, tip='') for i, n in tags.items()]]
    if path == '/x/relation/tag/user': return 0, {'501': '画画的'}
    if path == '/x/space/top/arc': return (0, dict(aid=10000 + topped[0], bvid=bv(topped[0]), title='置顶的视频', pic=host + 'cover-t.png', duration=60, stat=dict(view=5, danmaku=1), owner=dict(mid=1, name='x'), reason='看这个', pubdate=1700000000)) if topped else (53016, None)
    if path == '/x/article/categories': return 0, [dict(id=2, parent_id=0, name='动画', children=[dict(id=4, parent_id=2, name='动漫杂谈')]), dict(id=1, parent_id=0, name='游戏', children=[])]
    if path == '/x/article/recommends': return 0, [] if int(q['pn']) > 3 else [dict(id=int(q['cid']) * 10000 + int(q['pn']) * 100 + n, title=f'专栏 {q["cid"]}-{q["pn"]}-{n}', summary='这是摘要 ' * 20, image_urls=[host + (f'move-{n}.gif' if n == 2 else f'cover-r{n}.png')] if n % 3 else [], author=dict(mid=7, name=f'作者 {n}', face=host + 'face-1.png'), category=dict(id=4, name='动漫杂谈'), publish_time=1766900000, stats=dict(view=23456, like=78, reply=9)) for n in range(20)]
    if path == '/x/note/list/archive': return 0, dict(noteIds=[str(noted['id'])] if noted else [])
    if path == '/x/note/info': return 0, dict(title='t', content=noted['content'])
    if path == '/x/note/publish/list/archive': return 0, dict(list=[dict(cvid=9000 + n, title=f'公开笔记 {n}', summary='摘要', author=dict(name='记笔记的人', face=host + 'face-2.png'), pubtime='2026-11-30 23:22') for n in range(3)], page=dict(total=3, num=1, size=10))
    if path == '/x/community/lottery/prize_count_limit': return 0, dict(items=[])
    if path == '/lottery_svr/v1/lottery_svr/query_lottery_times': return 0, dict(lottery_times=1, max_times=10)
    if path == '/x/relation/tag': return 0, [fellow(n, 2) for n in range(int(q['tagid'] == '-10') or 8)]
    if path == '/x/relation/whispers': return 0, dict(list=[fellow(50, 1)])
    if path == '/x/relation/followings': return (22115, None) if mid == '8' else (0, dict(list=[fellow(n, 6 if n == 1 else 2) for n in range(9)], total=9))
    if path == '/x/relation/followings/search': return 0, dict(list=[fellow(3, 2)] if q['name'] == '朋友' else [], total=1)
    if path == '/x/relation/fans': return 0, dict(list=[fellow(n) for n in range((page - 1) * 24, min(page * 24, 100))], total=100)


# ---- 动态页
pushed = []
def plaza(path, q, host, who):
    if path == '/x/polymer/web-dynamic/v1/portal':
        if not who: return -101, None
        up = lambda n: dict(mid=6000 + n, uname=f'朋友 {n}' + '名字长一点' * (n % 3 == 1), face=host + f'face-q{n}.png', has_update=n < 3, is_reserve_recall=False)
        return 0, dict(my_info=dict(mid=who, name='测试甲', face=host + f'face-{who}.png', following='9', follower='743', dyns='45', vip=dict(type=2, status=1, label=dict(text='年度大会员')), level_info=dict(current_level=4), official=dict(role=0, type=-1)),
            live_users=dict(count=2, group='default', items=[dict(mid=6100 + n, uname=f'主播 {n}', face=host + f'face-l{n}.png', title='直播标题写长一点看省略', room_id=21 + n, jump_url=f'https://live.bilibili.com/{21 + n}') for n in range(2)]), up_list=dict(has_more=True, offset='15', items=[up(n) for n in range(15)]))
    if path == '/x/polymer/web-dynamic/v1/uplist': return 0, dict(has_more=False, offset='', items=[dict(mid=6000 + n, uname=f'朋友 {n}', face=host + f'face-q{n}.png', has_update=False) for n in range(15, 20)])
    if path == '/x/polymer/web-dynamic/v1/feed/all/update': return 0, dict(update_num='2' if pushed else '0')
    if path in ('/x/polymer/web-dynamic/v1/feed/all', '/x/polymer/web-dynamic/v1/feed/hot'):
        if path.endswith('all') and not who: return -101, None
        base = den('/x/polymer/web-dynamic/v1/feed/space', dict(host_mid='7'), host, who)[1]['items']; more = den('/x/polymer/web-dynamic/v1/feed/space', dict(host_mid='7', offset='30'), host, who)[1]['items']
        dots = [dict(label='取消关注', type='THREE_POINT_FOLLOWING', params={}, modal=None, jump_url=''), dict(label='举报', type='THREE_POINT_REPORT', params={}, modal=None, jump_url='')]
        own = [dict(label='置顶', type='THREE_POINT_TOP', params=dict(dynamic_id='1', status=False), modal=None), dict(label='删除', type='THREE_POINT_DELETE', params=dict(dyn_id_str='1', dyn_type=2, rid_str='1'), modal=dict(title='要删除动态吗？', content='动态删除后将无法恢复，请谨慎操作', confirm='确认删除', cancel='取消'))]
        def put(i, n, uid, **more_):
            i = json.loads(json.dumps(i)); i['id_str'] = str(n); m = i['modules']; m['module_author'].update(mid=uid, name=f'朋友 {uid - 6000}' if uid >= 6000 else '测试甲', face=host + f'face-{uid}.png', following=uid != 1001, type='AUTHOR_TYPE_NORMAL', pub_time='2小时前'); m['module_more'] = dict(three_point_items=own if uid == 1001 else dots); i['basic'] = dict(comment_type=1 if i['type'] == 'DYNAMIC_TYPE_AV' else 17, comment_id_str='10001' if i['type'] == 'DYNAMIC_TYPE_AV' else str(n)); m['module_dynamic'].update(more_); return i
        page = int(q.get('page') or 1); kind = q.get('type'); up = q.get('host_mid')
        if up: return 0, dict(items=[put(more[k], 9000 + k, int(up)) for k in range(4)], has_more=False, offset='', update_baseline='1')
        if kind == 'pgc':
            i = put(base[0], 8000, 6000); i['type'] = 'DYNAMIC_TYPE_PGC'; i['modules']['module_author'].update(type='AUTHOR_TYPE_PGC', name='某部番', pub_action='更新了', jump_url='//www.bilibili.com/bangumi/play/ss1'); i['modules']['module_dynamic'] = dict(major=dict(type='MAJOR_TYPE_PGC', pgc=dict(title='某部番：第 7 话 标题写长一点看两行', cover=host + 'cover-b.png', jump_url='https://www.bilibili.com/bangumi/play/ep1', badge=dict(text='国创'), stat=dict(play='6.9万', danmaku='192')))); return 0, dict(items=[i], has_more=False, offset='', update_baseline='1')
        if kind == 'video': return 0, dict(items=[put(more[k], 7000 + k, 6001) for k in range(10)], has_more=False, offset='', update_baseline='1')
        if page == 1:
            first = [put(x, 5000 + k, 6000 + k) for k, x in enumerate(base)]; first[0]['modules']['module_dynamic']['topic'] = dict(id=1, name='一个话题', jump_url='//www.bilibili.com/v/topic/detail?topic_id=1')
            first[5]['orig']['modules']['module_author']['following'] = False
            first.append(put(base[4], 5009, 1001, additional=dict(type='ADDITIONAL_TYPE_VOTE', vote=dict(vote_id=77, desc='今天吃什么', join_num=1180, choice_cnt=2)))); long_ = put(base[1], 5010, 6010); long_['modules']['module_dynamic']['major']['opus'].update(pics=[dict(url=host + 'cover-long.png', width=600, height=4000)]); long_['modules']['module_dynamic']['major']['opus']['summary']['has_more'] = True; first.append(long_)
            first.append(put(base[4], 5011, 6011, additional=dict(type='ADDITIONAL_TYPE_RESERVE', reserve=dict(rid=88, title='直播预约：一起看', reserve_total=1091, desc1=dict(text='12-30 19:00 直播'), desc2=dict(text='1091人预约'), button=dict(type=2, status=1, check=dict(text='已预约'), uncheck=dict(text='预约')))))) 
            if pushed: first.insert(0, put(base[2], 6666, 1001))
            return 0, dict(items=first, has_more=True, offset='o1', update_baseline='1')
        return 0, dict(items=[put(more[k], 5000 + page * 100 + k, 6000 + k) for k in range(10)] if page < 5 else [], has_more=page < 4, offset=f'o{page}', update_baseline='1')
    if path == '/x/topic/pub/search': return 0, dict(topic_items=[dict(id=100 + n, name=(q.get('keywords') or '推荐') + f'话题 {n}', stat_desc='23.3亿浏览·229.1万讨论') for n in range(20)] if q['page_num'] == '1' else [])
    if path == '/x/vote/vote_info': return 0, dict(vote_info=dict(vote_id=77, title='今天吃什么', join_num=1180, choice_cnt=2, end_time=int(time.time()) + 9999, status=1, name='测试甲', face=host + 'face-1001.png', options=[dict(opt_idx=n + 1, opt_desc=t, cnt=c) for n, (t, c) in enumerate([('米饭', 500), ('面条', 400), ('不吃', 280)])]))
    if path == '/x/dynamic/feed/dyn/banner': return 0, dict(banners=[dict(img_url=host + 'banner-c.png', link='https://www.bilibili.com/blackboard/x.html')])
    if path == '/x/web-interface/wbi/search/square': return 0, dict(trending=dict(title='热搜', list=[dict(keyword=f'热搜 {n}', show_name=f'热搜词 {n}' + '写长一点' * (n % 4), icon=host + 'face-h.png' if n < 2 else '') for n in range(10)]))


# ---- 历史和稍后再看。历史共 60 条：今天 5 条，昨天 6 条，再往前一直到一个月前；wiped 记着删过的
wiped = set()
# 消息中心。mails 是和 9001 聊的那些话，发出去一条，过一会儿对方会回一条
mails, KEY, words, gone = [], 7400000000000000001, ['广告', '加群', '屏蔽词长一点看看'], set()
tops, quiets = {9004}, {9003}


def mail(path, q, host, who):
    if not path.startswith(('/x/msgfeed/', '/x/sys-msg/', '/session_svr/v1/session_svr/get', '/session_svr/v1/session_svr/new', '/svr_sync/', '/link_setting/', '/x/im/link_setting/', '/x/polymer/pc-electron/')): return
    if not who: return -101, None
    if path.startswith('/x/sys-msg/') and q.get('csrf') != 'abc': trouble.append('系统通知没带校验码')
    now = int(time.time()); ago = lambda i: now - [60, 7200, 86500, 86400 * 3, 86400 * 400][i % 5] - i
    user = lambda i, **k: dict(mid=9000 + i, nickname=f'小明{i}', avatar=host + f'face-u{i % 9}.png', follow=i % 3 == 0, fans=0, **k)
    if path in ('/x/msgfeed/reply', '/x/msgfeed/at'):
        at = path.endswith('at'); start = 0 if not q.get('id') else 20; time_ = 'at_time' if at else 'reply_time'
        if start and time_ not in q: trouble.append('翻页没带时间')
        def one(i):
            it = dict(subject_id=100 + i, root_id=200 + i if i % 2 else 0, source_id=300 + i, target_id=400 + i if i % 2 or i == 2 else 0, type='reply', business_id=1, business='评论', title=f'我写的评论{i}', desc='', image='', uri='https://www.bilibili.com/video/' + bv(1), source_content=f'回复的内容{i}' + ('，长一点看看会不会换行，再写长一点，还要再长一点，写到第二行去才算数，后面随便写什么都行' * 2 if i % 3 == 1 else ''), target_reply_content='被回复的那条评论，也写长一点看看怎么省略，再写长一点，还要再长一点，写到头为止，看看省略号在哪里，再来几个字凑数' if i % 2 else '', at_details=[], hide_reply_button=False, hide_like_button=False, like_state=int(i % 4 == 2))
            if i % 5 == 0: it.update(type='video', business='视频', title='我的视频', image=host + f'cover-n{i}.png')
            if i % 5 == 3: it.update(type='dynamic', business='动态', title='我的动态', business_id=17)
            if i % 5 == 4: it.update(type='danmu', business='弹幕', title='我发的弹幕', business_id=0, danmu=dict(aid=1, progress=5000), target_id=0)
            if i == 2: it.update(source_content='叫一下 @测试甲 看这里', at_details=[dict(mid=int(who), nickname='测试甲')])
            return {'id': 1000 - i, 'user': user(i), 'item': it, 'counts': 1 + 4 * (i == 5), 'is_multi': int(i == 5), time_: ago(i)}
        return 0, dict(cursor=dict(is_end=start > 0, id=1000 - start - 19, time=ago(19)), items=[one(i) for i in range(start, start + (5 if start else 20)) if 1000 - i not in gone], last_view_at=now - 86400 * 2)
    if path == '/x/msgfeed/like_detail':
        n = (int(q['pn']) - 1) * 20
        if n and q.get('last_mid') != '9019': trouble.append('点赞详情翻页不对')
        return 0, dict(card=dict(item_id=5, business='视频', title='被赞的视频', desc='', image=host + 'cover-n1.png', uri='https://www.bilibili.com/video/' + bv(2)), items=[dict(user=user(i), like_time=now - i * 5000) for i in range(n, n + (20 if not n else 3))], page=dict(is_end=n > 0))
    if path == '/x/msgfeed/like':
        start = 0 if not q.get('id') else 20
        one = lambda i, n: dict(id=500 - i, users=[user(i * 3 + k) for k in range(min(n, 3))], item=dict(item_id=600 + i, type='reply' if i % 5 == 0 else 'video', ctime=now - 86400 * i, detail_name=f'评论所在的视频{i}', business=['评论', '视频', '动态', '弹幕', '专栏'][i % 5], title=f'被赞的东西{i}，长一点看看能放几行放不下会怎么样再长一点', desc='', image=host + f'cover-n{i}.png' if i % 5 == 1 else '', uri='https://www.bilibili.com/video/' + bv(2)), counts=n, like_time=now - 3600 * i - 60, notice_state=int(i % 6 == 4))
        return 0, dict(latest=dict(items=[] if start else [one(0, 1), one(1, 2), one(2, 35)], last_view_at=now - 10000), total=dict(cursor=dict(is_end=start > 0, id=477, time=now - 90000), items=[one(i + 3, [1, 2, 3, 120][i % 4]) for i in range(start, start + (4 if start else 20)) if 497 - i not in gone]))
    note = lambda i: dict(id=7000 - i, cursor=(now - i * 86400) * 10 ** 9, title=f'通知标题{i}', content='通知内容，带链接 #{点这里}{"https://www.bilibili.com/video/' + bv(1) + '"} 后面还有字' if i % 3 == 0 else json.dumps(dict(web='看 https://www.bilibili.com/read/cv1 这里')) if i % 3 == 1 else f'短的通知{i}\n第二行', time_at=time.strftime('%Y-%m-%d %H:%M:%S', time.localtime(now - i * 86400)))
    if path == '/x/sys-msg/query_unified_notify': return 0, dict(system_notify_list=[note(i) for i in (1, 4)])
    if path == '/x/sys-msg/query_user_notify': return 0, dict(system_notify_list=[note(i) for i in (0, 2, 3, 5)])
    if path == '/x/sys-msg/query_notify_list': return 0, [note(i) for i in range(5, 9)] if q['cursor'].startswith(str(now - 5 * 86400)[:7]) else []
    if path == '/x/sys-msg/update_cursor': return 0, {}
    if path == '/link_setting/v1/link_setting/get': return 0, dict(msg_notify=1, ai_intercept=1, should_receive_group=1, is_group_fold=1, receive_unfollow_msg=1, show_unfollowed_msg=1, set_comment=0, set_at=1, set_like=0)
    if path.endswith('/is_limit'): return 0, dict(is_limit=int(q['uid'] == '9003'), limit_msg='该用户已被封禁～')
    if path.endswith('/get_session_ss'): return 0, dict(show_push_setting=int(q['talker_uid'] == '9001'), push_setting=0, follow_status=2)
    if path.endswith('/get_block_words'): return 0, dict(words=[dict(content=w) for w in words], max_words_size=100, max_word_length=20)
    if path.endswith('/user/cards'): return 0, {m: dict(name=f'小明{int(m) - 9000}' + '名字长一点看看怎么省略' * (int(m) % 3 == 2), face=host + f'face-u{int(m) % 9}.png') for m in q['uids'].split(',')}
    text = lambda t: json.dumps(dict(content=t))
    if not mails:
        film = dict(author='小明', headline='', id=170001, source=5, thumb=host + 'cover-n3.png', title='分享的视频标题，长一点看看能放几行放不下会怎么样再长一点，还要再长一点', bvid=bv(1), url='')
        for me, kind, body in [(0, 1, text(f'很早以前的第 {i} 句')) for i in range(30)] + [(0, 1, text('第一句话')), (1, 1, text('我回的话，长一点看看怎么换行，再写长一点，还要再长一点，写到第二行去才算数，后面随便写什么都行[doge]')), (0, 1, text('带网址 https://www.bilibili.com/video/' + bv(1) + ' 和表情[doge]')), (0, 2, json.dumps(dict(url=host + 'cover-m1.png', width=300, height=300))), (1, 2, json.dumps(dict(url=host + 'cover-m2.png', width=600, height=300))), (0, 7, json.dumps(film)), (1, 7, json.dumps(dict(film, source=11, title='分享的动态', author='小红'))), (0, 11, json.dumps(dict(title='投稿通知的视频', times=200, cover=host + 'cover-m3.png', rid=170001, bvid=bv(2), view=10000, danmaku=20, pub_date=now - 86400, attach_msg=dict(id=1, content='UP 主说的一句话')))), (0, 10, json.dumps(dict(title='通知卡片标题', text='通知卡片内容，长一点看看怎么换行，再写长一点', jump_text='查看详情', jump_uri='https://www.bilibili.com/', modules=[dict(title='名称', detail='东西'), dict(title='时间', detail='今天')]))), (0, 18, json.dumps(dict(content='[{"text":"对方关注你之前，最多只能发一条消息"}]'))), (1, 1, text('说错话了')), (1, 5, str(KEY + 40)), (0, 99, '{}')]:
            i = len(mails); mails.append(dict(sender_uid=int(who) if me else 9001, receiver_id=9001 if me else int(who), receiver_type=1, msg_type=kind, content=body, msg_seqno=i + 1, timestamp=now - 86400 * 2 + i * (4000 if i % 6 == 0 else 20), msg_key=KEY + i, msg_status=int(i == 40), notify_code=''))
    if path.endswith('/fetch_session_msgs'):
        mine = mails if q['talker_id'] == '9001' else [dict(mails[30], msg_key=KEY + 500 + int(q['talker_id']), msg_seqno=1, sender_uid=int(q['talker_id']))]
        if q.get('begin_seqno'): got = [m for m in mine if m['msg_seqno'] > int(q['begin_seqno'])]
        elif q.get('end_seqno'): got = [m for m in mine if m['msg_seqno'] < int(q['end_seqno'])][-20:]
        else: got = mine[-20:]
        return 0, dict(messages=got[::-1], has_more=int(bool(got) and got[0]['msg_seqno'] > 1), min_seqno=got[0]['msg_seqno'] if got else 0, max_seqno=got[-1]['msg_seqno'] if got else 0, e_infos=[dict(text='[doge]', url=host + 'cover-doge.png', size=1)])
    def talk(i, **k):
        last = mails[-1] if i == 1 and len(mails) > 43 else dict(sender_uid=9000 + i, msg_type=1, content=text(f'最后一句话{i}，长一点看看怎么省略掉'), msg_seqno=3, msg_status=0)
        return dict(dict(talker_id=9000 + i, session_type=1, top_ts=now * 10 ** 6 if 9000 + i in tops else 0, is_follow=1, is_dnd=int(9000 + i in quiets), ack_seqno=1, session_ts=(now - i * 40000 if i != 1 or len(mails) < 44 else mails[-1]['timestamp'] + 1) * 10 ** 6, unread_count=[3, 2, 120, 5, 0][i % 5], last_msg=last, max_seqno=mails[-1]['msg_seqno'] if i == 1 else 3, biz_msg_unread_count=0), **k)
    if path.endswith('/new_sessions'):
        # 我说了一句，对方过一会儿回一句
        if len(mails) > 43 and mails[-1]['sender_uid'] == int(who): i = len(mails); mails.append(dict(mails[-1], sender_uid=9001, receiver_id=int(who), msg_type=1, content=text('对方回的话'), msg_seqno=i + 1, msg_key=KEY + 100 + i, timestamp=now + 1)); return 0, dict(session_list=[talk(1, unread_count=1)], has_more=0)
        return 0, dict(session_list=None, has_more=0)
    kind = q['session_type']
    if kind == '2': return 0, dict(session_list=[talk(50 + i, is_follow=0) for i in range(1 if q.get('size') else 3)], has_more=0)
    if kind == '3': return 0, dict(session_list=[talk(60, session_type=2, group_name='某个应援团', group_cover=host + 'cover-g.png')], has_more=0)
    if kind == '5': return 0, dict(session_list=None, has_more=0)
    start = 10 if q.get('end_ts') else 0
    return 0, dict(session_list=[talk(i) for i in range(start, start + (4 if start else 10)) if 9000 + i not in gone], has_more=int(not start))


# 番剧和电影。700 国创能放，701 地区不行，702 电影试看，703 要大会员，704 加密的，705 只有一集
chased = {}


def show(path, q, host, who):
    if not path.startswith('/pgc/') or path == '/pgc/review/user' and q.get('media_id') != '9700': return
    base = host.replace('/pic/', ''); now = int(time.time())
    def one(ss, i, title, long='', badge='', text='', color='#FF7F24'):
        n = (ss - 700) * 100 + i
        return dict(aid=30000 + n, bvid='BV1ep' + format(n, '07d'), cid=31000 + n, id=ss * 1000 + i, ep_id=ss * 1000 + i, title=title, long_title=long, show_title=f'第{title}话 {long}' if title.isdigit() else f'{title} {long}'.strip(), cover=host + f'cover-ep{n % 9}.png', badge=badge, badge_info=dict(bg_color=color, bg_color_night=color, text=text or badge), duration=40000, pub_time=now)
    def season(ss):
        name = {700: '凡人的故事', 701: '看不了的番', 702: '一部电影', 703: '会员番', 704: '加密的番', 705: '单集'}[ss]; kind = {700: 4, 702: 2, 705: 5}.get(ss, 1); size = {700: 60, 702: 1, 705: 1}.get(ss, 8)
        eps = [one(ss, i + 1, '正片' if size == 1 else str(i + 1), '' if size == 1 else f'这一话的名字 {i + 1}', '' if not i else '限免' if ss != 701 else '受限', color='#999999' if ss == 701 else '#FF7F24') for i in range(size)]
        extras = [dict(id=71, title='特别花絮', type=2, episodes=[one(ss, 500 + i, f'导视 PV{i}', '边界大战拉开帷幕' if i % 2 else '') for i in range(70)]), dict(id=72, title='预告', type=1, episodes=[one(ss, 600 + i, f'预告{i}') for i in range(3)])] if ss == 700 else []
        follow = chased.get(str(ss), 0)
        return dict(season_id=ss, media_id=9000 + ss, title=name, season_title=name, type=kind, cover=host + f'cover-ss{ss}.png', evaluate='看机智的小子如何稳健发展、步步为营，战魔道、夺至宝、驰骋星海、快意恩仇，成为纵横三界的强者。他日仙界重相逢，一声道友尽沧桑。' * 2, actors='配音导演：甲\n统筹：乙\n主角：丙', staff='导演：丁', styles=['小说改', '玄幻', '热血'], publish=dict(pub_time='2020-07-25 11:00:00'), new_ep=dict(desc='每周六 11:00 更新', id=1), rating=dict(score=9.7, count=505000), stat=dict(views=7870000000, danmakus=45772000, follow_text='1827.5万追番'),
            positive=dict(id=70, title='正片'), episodes=eps, section=extras, seasons=[dict(season_id=n, season_title=t, cover=host + 'cover-s.png') for n, t in ((700, '第一季'), (701, '第二季'), (703, '剧场版'))] if ss in (700, 701, 703) else [], user_status=dict(follow=int(follow > 0), follow_status=follow or 2, progress=dict(last_ep_id=ss * 1000 + 3, last_time=5) if who and ss == 700 else None),
            up_info=dict(mid=98, uname='官方账号', avatar=host + 'face-up.png', vip_status=1) if ss == 700 else None)
    if path == '/pgc/view/web/season':
        ss = int(q['season_id']) if q.get('season_id') else int(q['ep_id']) // 1000
        return (0, season(ss)) if 700 <= ss <= 705 else (-404, None)
    if path == '/pgc/review/user': return 0, dict(media=dict(season_id=700))
    if path == '/pgc/view/web/ep/page':
        named = [dict(title=t) for t in ('1-17：风起天南', '18-21：燕家堡之战', '22-60：魔道争锋')]
        return 0, dict(sections=[dict(section_id=70, pages_meta=named)] if q['season_id'] == '700' else [])
    if path == '/pgc/season/web/related/recommend': return 0, dict(season=[dict(season_id=701 + i % 3, title=f'相关的番 {i}，名字写长一点看看折行' if i % 2 else f'相关的番 {i}', cover=host + f'cover-k{i}.png', new_ep=dict(cover=host + f'cover-k{i}.png', index_show='全12话'), stat=dict(view=6521000, danmaku=8883)) for i in range(12)])
    if path == '/pgc/season/episode/web/info': return 0, dict(episode_id=int(q['ep_id']), stat=dict(like=713000, coin=501000, favorite=271000, share=79000, reply=43154, view=9), user_community=dict(like=0, coin_number=0, favorite=0, is_original=1), related_up=[dict(mid=98, uname='官方账号')])
    if path == '/pgc/view/web/season/user/status': return 0, dict(dialog=dict(title='成为大会员观看', desc='大会员专享'))
    if path == '/pgc/player/web/v2/playurl':
        ss = int(q['ep_id']) // 1000
        if saving and ss == 700: return 0, dict(play_check=dict(play_detail='PLAY_WHOLE'), video_info=dict(saving['data'], is_preview=0, is_drm=False, clip_info_list=[]))
        if 'drm_tech_type' in q: trouble.append('不该说自己会解 DRM')
        if ss == 701: return 0, dict(play_check=dict(play_detail='PLAY_NONE', limit_play_reason='AREA_LIMIT'))
        if ss == 703: return 0, dict(play_check=dict(play_detail='PLAY_NONE', limit_play_reason='PAY'))
        forms = [dict(quality=n, new_description=str(n), need_vip=n == 120) for n in (120, 80, 32)]
        if ss == 702: return 0, dict(play_check=dict(play_detail='PLAY_PREVIEW', limit_play_reason='PAY'), video_info=dict(is_preview=1, quality=32, support_formats=forms, durl=[dict(url=base + '/clip.mp4')], clip_info_list=[]), view_info=dict(end_page=dict(dialog=dict(title=dict(text='试看已结束，本片是大会员专享内容')))))
        file = lambda n: dict(baseUrl=f'{base}/one/{n}.m4s', backupUrl=[])
        return 0, dict(play_check=dict(play_detail='PLAY_WHOLE'), video_info=dict(is_preview=0, is_drm=ss == 704, quality=80, support_formats=forms, dash=dict(video=[dict(id=n, codecs='avc1.64001F', bandwidth=1000, **file(str(n))) for n in (80, 32)], audio=[dict(id=30280, bandwidth=1, **file('a'))]), clip_info_list=[dict(start=2, end=20, clipType='CLIP_TYPE_OP')]))


# ---- 频道页：番剧、国创是新接口，电影那几个是旧接口
def aisle(path, q, host):
    base = 'https://www.bilibili.com/bangumi/play/ss'
    def one(n, word='作品', **more): return dict(dict(season_id=700 + n % 6, title=f'{word} {n}' if n % 3 else f'{word} {n} 名字特别特别特别长的那种', sub_title=f'一句话介绍 {n}', cover=host + f'cover-p{n}.png', hover=dict(img=host + f'cover-w{n}.png', text=[['热血', '搞笑', '奇幻'][n % 3], ['漫画改', '原创'][n % 2], f'全{n + 1}话']), rating=f'{9 - n % 4 * .3:.1f}', rating_count=70000 + n, evaluate='很长的介绍，讲了一个很长很长的故事，长到两行都放不下，后面要省略掉才行。' * 2, link=base + str(700 + n % 6), user_status=dict(follow=int(n == 1))), **more)
    if path == '/pgc/page/web/special/supply': return 0, dict(modules=[dict(style='web_operation_h', title='限时免费', items=[one(n, '限免') for n in range(6)])] if q['name'] == 'anime' else [])
    if path in ('/pgc/page/web/v3', '/pgc/page/web/v2'):
        name = q['name']; new = path.endswith('v3')
        if name == 'variety': return -500, None
        if new != (name in ('anime', 'guochuang')): return 0, dict(modules=[])
        order = [dict(name=n, url=f'https://www.bilibili.com/{name}/index/#st=1&order={k}') for n, k in (('追番人数', 3), ('更新时间', 0), ('最高评分', 4), ('播放数量', 2))]; style = [dict(name=n, url=f'https://www.bilibili.com/{name}/index/#st=1&style_id={k}') for n, k in (('原创', 10010), ('漫画改', 10011), ('热血', 10016))]
        index = [dict(field='order', name='索引', values=order), dict(field='style_id', name='类型风格', values=style), dict(field='year', name='首播时间', values=[])]
        v = 'v3' if new else 'v2'
        mods = [dict(style='web_banner_v4' if new else 'web_banner_v2', title='banner', items=[one(n, '大图', play_title='大图的一句话', big_cover=host + f'cover-b{n}.png') for n in range(7)]), dict(style='web_index_' + v, title='索引', items=index),
            dict(style='web_rank_' + v, title='电影热播榜' if name == 'movie' else '热播榜', items=[one(n, '榜单') for n in range(42 if new else 7)]), dict(style='web_hot_' + v, title='新热推荐', items=[one(n, '新热', **(dict(inline=dict(ep_id=700001 + n, start_time=3, end_time=5)) if new else {})) for n in range(6 if new else 8)])]
        if name == 'guochuang': mods += [dict(style='web_archive', title='编辑精选', items=[dict(title=f'预告 {n}', cover=host + f'cover-a{n}.png', link=f'https://www.bilibili.com/video/{bv(n)}', upper=dict(up_name='官方')) for n in range(12)]), dict(style='web_operation_h_b_v3', title='运营', items=[dict(title='', cover=host + f'cover-h{n}.png', link='https://www.bilibili.com/blackboard/x.html') for n in range(3)])]
        if not new: mods += [dict(style='web_column', title='专题', items=[dict(title=f'专题 {n}', sub_title='说明', cover=host + f'cover-c{n}.png', link='https://www.bilibili.com/blackboard/x.html') for n in range(3)]), dict(style='web_operation_v', title='即将上线', items=[one(n, '即将') for n in range(7)])]
        return 0, dict(modules=mods + [dict(style='web_feed_' + v, title='猜你喜欢', items=[dict(sub_items=[one(n, '猜') | dict(season_id=1000 + n) for n in range(28)])] if new else [one(n, '更多') | dict(season_id=1000 + n) for n in range(14)])])
    if path == '/pgc/page/web/v3/feed':
        at = int(q['coursor']); return 0, dict(coursor=at + 29, has_next=at < 58, items=[dict(sub_items=[one(at + n, '猜') | dict(season_id=1000 + at + n) for n in range(28)])])
    if path == '/x/web-show/region/banner': return 0, dict(region_banner_list=[dict(image=host + f'cover-z{n}.png', title=f'活动横幅 {n}', sub_title='', url='https://www.bilibili.com/blackboard/x.html', rid=int(q['region_id'])) for n in range(2)])
    if path in ('/x/web-interface/region/feed/rcmd', '/x/web-interface/popular', '/x/web-interface/ranking/v2'):
        region = path.endswith('rcmd'); at = (int(q.get('display_id') or q.get('pn') or 1) - 1) * 20
        if q.get('from_region') == '1007': return -500, None
        film = lambda n: dict(aid=10000 + n, bvid=bv(n), cid=20000 + n, title=f'分区视频 {n}，标题长一点看看两行以后怎么省略掉再长一点' if n % 2 else f'分区视频 {n}', duration=60 + n, pubdate=int(time.time()) - n * 5000, stat=dict(view=32616 * n, like=9, danmaku=27 * n), **(dict(cover=host + f'cover-{n}.png', author=dict(mid=70 + n, name=f'UP {n}')) if region else dict(pic=host + f'cover-{n}.png', owner=dict(mid=70 + n, name=f'UP {n}'))))
        got = [film(n) for n in range(at, at + (15 if region else 100 if 'ranking' in path else 20))] if at < 80 else []
        return 0, dict(archives=got) if region else dict(list=got, no_more=at >= 60, note='榜单每天更新')
    if path in ('/pgc/web/rank/list', '/pgc/season/rank/web/list'): return 0, dict(list=[dict(one(n, '热播'), ss_horizontal_cover=host + f'cover-l{n}.png', new_ep=dict(index_show=f'更新至第{n + 1}话')) for n in range(30)])
    if path == '/pgc/web/timeline/v2':
        noon = time.mktime(time.localtime()[:3] + (0, 0, 0, 0, 0, -1))
        def ep(d, n): return dict(season_id=700 + n % 6, title=f'{d} 号更新的番 {n}', cover=host + f'cover-t{n}.png', square_cover=host + f'cover-q{n}.png', ep_cover=host + f'cover-e{n}.png', follows='35.3万追番', pub_index=f'第{n + 1}话', pub_time=f'{10 + n // 2}:00', pub_ts=int(noon + d * 86400 + (10 + n // 2) * 3600), published=int(d < 0), delay=int(n == 3), delay_index='第4话', delay_reason='停更一周')
        days = [dict(date=time.strftime('%m-%d', time.localtime(noon + d * 86400)), day_of_week=time.localtime(noon + d * 86400).tm_wday + 1, is_today=int(d == 0), episodes=[ep(d, n) for n in range(0 if d == 2 else 7)]) for d in range(-6, 7)]
        return 0, dict(latest=[ep(-1, n) for n in range(10)], timeline=days)
    if path == '/pgc/season/index/condition': return 0, dict(order=[dict(field=f, name=n, sort=s) for f, n, s in (('3', '追番人数', '0,1'), ('0', '更新时间', '0,1'), ('4', '最高评分', '0'))], filter=[dict(field='area', name='地区', values=[dict(keyword='-1', name='全部'), dict(keyword='2', name='日本'), dict(keyword='1,3', name='其他')]), dict(field='style_id', name='风格', values=[dict(keyword='-1', name='全部'), dict(keyword='10010', name='原创'), dict(keyword='10011', name='漫画改')])])
    if path == '/pgc/season/index/result':
        asked.append(dict(q, index=1)); page = int(q['page'])
        return 0, dict(total=95, list=[] if q.get('area') == '1,3' else [one((page - 1) * 20 + n, '索引') | dict(index_show='全12话', order='554.3万追番', badge='大会员' if n % 4 == 0 else '', badge_info=dict(bg_color='#FB7299')) for n in range(20)])


# ---- 专栏和图文。编号 1 开头的是专栏，2 开头的是图文动态，404 没有
def paper(path, q, host, who):
    if path == '/x/polymer/web-dynamic/v1/detail' and q.get('type') == '64': return (-404, None) if q['rid'] == '404' else (0, dict(item=dict(id_str='1' + q['rid'].zfill(18), type='DYNAMIC_TYPE_ARTICLE')))
    if path != '/x/polymer/web-dynamic/v1/opus/detail': return
    article = q['id'].startswith('1')
    if q['id'] == '404': return -404, None
    word = lambda t, **k: dict(type='TEXT_NODE_TYPE_WORD', word=dict(words=t, font_size=k.pop('size', 17), color=k.pop('color', ''), dark_color=k.pop('dark', ''), style=dict(dict(bold=False, italic=False, strikethrough=False, underline=False), **k)))
    rich = lambda kind, t, **k: dict(type='TEXT_NODE_TYPE_RICH', rich=dict(dict(type='RICH_TEXT_NODE_TYPE_' + kind, text=t, orig_text=t), **k))
    para = lambda kind, **k: dict(dict(para_type=kind, align=0, format=dict(align=k.pop('align', 0)), text=None, pic=None), **k)
    text = lambda *n, **k: para(1, text=dict(nodes=list(n)), **k)
    pic = lambda n, w=1200, h=700, c='': dict(url=host + f'cover-o{n}.png', width=w, height=h, comment=c)
    body = [text(word('普通的一段话。' * 12)), para(8, heading=dict(level=1, nodes=[word('第一章', size=24)])), text(word('加粗', bold=True), word('，斜体', italic=True), word('，划掉', strikethrough=True), word('，红字', color='#ee230d', dark='#ff654e'), word('，<b>不是代码</b> & 符号')),
        para(2, pic=dict(style=1, pics=[pic(1, c='图片下面的说明')])), text(rich('AT', '@某人', rid='77'), word(' 看 '), rich('BV', '一个视频', rid=bv(3)), word(' 和 '), rich('WEB', '网页链接', jump_url='https://example.com/x'), rich('EMOJI', '[doge]', emoji=dict(icon_url=host + 'cover-1.png', size=1, text='[doge]'))), para(3, line=dict(line_type=1)),
        para(4, text=dict(nodes=[word('引用的一段话，长一点看看会不会折行。' * 4)])), para(5, list=dict(style=1, items=[dict(level=1, order=1, nodes=[word('第一条')]), dict(level=2, order=1, nodes=[word('缩进一层的，长一点看看折行以后对不对齐。' * 4)]), dict(level=1, order=2, nodes=[word('第二条')])])),
        para(8, heading=dict(level=2, nodes=[word('第二节', size=20)])), para(6, link_card=dict(card=dict(type='LINK_CARD_TYPE_UGC', oid='1', ugc=dict(title='正文里插的视频', cover=host + 'cover-7.png', desc_second='1.2万播放', jump_url='//www.bilibili.com/video/' + bv(7))))), para(7, code=dict(lang='cpp', content='int main() {\n    return 0;\n}')),
        para(2, pic=dict(style=2, pics=[pic(n) for n in range(2, 6)])), text(word('居中的字'), align=1), para(2, pic=dict(style=1, pics=[pic(9, 800, 2400)])), text(word('最后一段。' * 30))]
    if not article: body = [text(word('图文动态的字')), text(rich('TOPIC', '#话题#', jump_url='//search.bilibili.com/all?keyword=x'))]
    n = dict(forbidden=False, status=False)
    return 0, dict(item=dict(id_str=q['id'], type=1, basic=dict(comment_type=12 if article else 11, comment_id_str='53918931' if article else '777', rid_str='1', title='x', uid='77'), modules=([dict(module_type='MODULE_TYPE_TOP', module_top=dict(display=dict(type=1, album=dict(pics=[pic(0, 1600, 900)] if article else [pic(n, 900, 900) for n in range(3)]))))]) + ([dict(module_type='MODULE_TYPE_TITLE', module_title=dict(text='专栏的标题，写长一点看看两行的时候是什么样子，再长一点再长一点'))] if article else []) + [
        dict(module_type='MODULE_TYPE_AUTHOR', module_author=dict(mid=77, name='写专栏的人', face=host + 'face-77.png', pub_time='2026年11月15日 09:40', pub_ts='1794706813', following=False, vip=dict(nickname_color=''))), dict(module_type='MODULE_TYPE_TOPIC', module_topic=dict(id='1', name='话题名字')), dict(module_type='MODULE_TYPE_CONTENT', module_content=dict(paragraphs=body)),
        dict(module_type='MODULE_TYPE_COPYRIGHT', module_copyright=dict(left_text='本文为我原创，未经授权禁止转载', right_text='cv53918931')), dict(module_type='MODULE_TYPE_STAT', module_stat=dict(like=dict(n, count=2912), coin=dict(n, count=1440), favorite=dict(n, count=8150), comment=dict(n, count=290), forward=dict(n, count=46)))]))


# ---- 直播。6 号在播，7 号没开播，404 没有；弹幕走 /sub 那条连接
def booth(path, q, host, who):
    base = host.replace('/pic/', '')
    def one(n): return dict(roomid=600 + n, uid=70 + n, title=f'第 {n} 个直播间，标题长一点看看怎么省略掉再长一点', uname=f'主播 {n}', face=host + f'face-{n}.png', user_cover=host + f'cover-l{n}.png', online=291101 - n, area_v2_name='无畏契约', watched_show=dict(text_small='1.2万'))
    if path == '/room/v1/Area/getList': return 0, [dict(id=str(i + 1), name=t, list=[dict(id=str(k * 10 + i), name=f'{t}分类{k}') for k in range(30)]) for i, t in enumerate(('娱乐', '网游', '手游', '单机游戏'))]
    if path == '/room/v3/area/getRoomList':
        asked.append(dict(q, live=1)); page = int(q['page']); return 0, dict(count=70, list=[one((page - 1) * 30 + n) for n in range(30 if page < 3 else 10)] if q['area_id'] != '31' else [])
    if path == '/xlive/web-ucenter/user/following': return 0, dict(totalPage=2, list=[dict(one(n), live_status=int(n < 3)) for n in range(9)])
    if path == '/x/relation': return 0, dict(attribute=0)
    if path == '/x/space/topphoto/mall': return (0, [dict(id=n, product_name=f'头图{n}', category=[1, 1, 1, 2, 0][n % 5], l_img=host + f'banner-{n}.png', l_200h_img='' if n % 2 else host + f'banner-{n}.png') for n in range(1, 16)]) if who else (-101, None)
    if path == '/audio/music-service/web/song/upper':
        return 0, dict(curPage=int(q['pn']), pageCount=1, totalSize=3, pageSize=30, data=[dict(id=500 + n, title=f'第 {n} 首歌', cover=host + f'cover-s{n}.png', uname='空间主人', author='歌手', duration=40, passtime=1501640683, statistic=dict(play=12345 * n)) for n in range(1, 4)])
    if path == '/audio/music-service-c/web/song/info': return 0, dict(id=int(q['sid']), title='网址点进来的歌', cover=host + 'cover-s9.png', uname='空间主人', author='歌手', duration=40)
    if path == '/audio/music-service-c/web/url': return (72000000, None) if q['sid'] == '503' else (0, dict(sid=int(q['sid']), cdns=[host.replace('/pic/', '/one/a.m4s')]))
    if path == '/x/relation/blacks':
        page = int(q['pn']); left = [n for n in range(1, 24) if str(7000 + n) not in freed]
        return (0, dict(total=len(left), list=[dict(mid=7000 + n, uname=f'拉黑的人{n}', face=host + f'face-{n}.png') for n in left[(page - 1) * 20:page * 20]])) if who else (-101, None)
    if path == '/room/v1/Room/get_info':
        n = int(q['room_id'])
        return (1, None) if n == 404 else (0, dict(uid=70, room_id=n if n > 100 else 60000 + n, short_id=n, title='直播间的标题', user_cover=host + 'cover-l0.png', keyframe=host + 'cover-l0.png', live_status=0 if n == 7 else 1, area_name='无畏契约', parent_area_name='网游', online=1))
    if path == '/live_user/v1/Master/info': return 0, dict(info=dict(uid=70, uname='主播甲', face=host + 'face-70.png'), follower_num=24101, room_news=dict(content='每天晚上八点开播'))
    if path == '/xlive/web-room/v1/dM/gethistory': return 0, dict(room=[dict(nickname='老观众', text='之前发的', uid=88, medal=[12, '牌子'])])
    if path == '/xlive/web-room/v1/giftPanel/roomGiftList':
        gift = lambda n, price: dict(id=30000 + n, name=f'礼物{n}', price=price, coin_type='gold', img_basic=host + f'cover-g{n}.png', webp='', gif='', desc='送给主播的心意', corner_mark='新' if n == 2 else '', max_send_limit=5000, privilege_required=0, count_map=[dict(num=1, text=''), dict(num=10, text='十全十美'), dict(num=520, text='我爱你')])
        return 0, dict(gift_config=dict(base_config=dict(list=[gift(n, 100 * 5 ** (n % 5)) for n in range(1, 31)]), room_config=[]), gift_data=dict(room_gift_list=dict(gold_list=[dict(gift_id=30000 + n, position=n) for n in range(1, 31)])))
    if path == '/xlive/revenue/v1/wallet/myWallet': return (0, dict(gold=purse[0], silver=0)) if who else (-101, None)
    if path == '/xlive/general-interface/v1/fullScSpecialEffect/GetEffectConfListV2':
        one = lambda n, *gifts: dict(id=n, type=1, web_mp4=host.replace('/pic/', '/fx.mp4'), web_mp4_json=host.replace('/pic/', '/fx.json'), bind_gift_ids=list(gifts))
        return 0, dict(full_sc_resource=dict(conf_list=[one(1, 30005), one(2, 0), dict(id=3, type=1, web_mp4='', web_mp4_json='', bind_gift_ids=[30006]), dict(id=4, type=1, web_mp4='https://evil.example/x.mp4', web_mp4_json='https://evil.example/x.json', bind_gift_ids=[30007])]))
    if path == '/av/v1/SuperChat/config':
        return (0, dict(goods_id=12, placeholder='说点什么', price_configs=[dict(id=n, level=n, price=p, second=s, limit=l, background_color='#EDF5FF', background_bottom_color=c) for n, p, s, l, c in ((1, 30, 60, 40, '#2A60B2'), (2, 50, 120, 50, '#427D9E'), (3, 100, 300, 60, '#E2B52B'))])) if who else (3, None)
    if path == '/av/v1/SuperChat/getMessageList':
        now = int(time.time()); return 0, dict(list=[dict(id=77, uid=701, price=50, message='进来之前就有的', start_time=now - 60, end_time=now + 300, background_color='#EDF5FF', background_bottom_color='#427D9E', user_info=dict(uname='早就来了', face=host + 'face-3.png'))])
    if path == '/xlive/web-room/v1/gift/bag_list': return (0, dict(list=[dict(bag_id=9001, gift_id=30001, gift_name='礼物1', gift_num=sack[0], corner_mark='3天', img=host + 'cover-g1.png')] if sack[0] else [])) if who else (-101, None)
    if path == '/xlive/web-ucenter/v2/emoticon/GetEmoticons':
        face = lambda k, n, open_=1: dict(emoji=f'[小{n}]' if k == 3 else f'大表情{n}', url=host + f'face-{n}.png', emoticon_unique=f'official_{k}{n}', perm=open_, unlock_show_text='舰长才能用')
        return (0, dict(data=[dict(pkg_id=1, pkg_name='小表情', pkg_type=3, current_cover=host + 'face-1.png', emoticons=[face(3, n) for n in range(20)]), dict(pkg_id=2, pkg_name='房间表情', pkg_type=2, current_cover=host + 'face-2.png', emoticons=[face(2, n, int(n != 3)) for n in range(8)])])) if who else (-101, None)
    if path == '/xlive/app-ucenter/v1/fansMedal/panel':
        medal = lambda n: dict(medal=dict(medal_id=700 + n, medal_name=f'牌{n}', level=10 + n, medal_color_start=0x5866c7, target_id=70 if n == 1 else 900 + n, is_lighted=int(n != 1), wearing_status=int(worn[0] == 700 + n), intimacy=120, next_intimacy=500), anchor_info=dict(nick_name=f'主播 {n}'))
        return (0, dict(special_list=[medal(1)], list=[medal(n) for n in range(2, 6)])) if who else (-101, None)
    if path == '/xlive/general-interface/v1/rank/queryContributionRank': return 0, dict(item=[dict(uid=8000 + n, name=f'榜上第 {n}', face=host + f'face-{n}.png', rank=n, score=1000 - n) for n in range(1, 21)])
    if path == '/room/v1/Danmu/getConf': return 0, dict(token='key-1', host_server_list=[dict(host='x.chat.bilibili.com', wss_port=443)])
    if path == '/xlive/web-room/v2/index/getRoomPlayInfo':
        qn = int(q['qn']); names = [dict(qn=n, desc=t) for n, t in ((10000, '原画'), (400, '蓝光'), (250, '超清'))]
        codec = dict(codec_name='avc', current_qn=qn, accept_qn=[10000, 400, 250], base_url=f'/one/{80 if qn == 10000 else 32}.m4s?', url_info=[dict(host=base, extra='line=1'), dict(host=base, extra='line=2')])
        codecs = [codec]
        # 有的直播间 HEVC 没有原画，最高只到蓝光
        if split: codecs.append(dict(codec, codec_name='hevc', current_qn=min(qn, 400), accept_qn=[400, 250], base_url='/one/32.m4s?'))
        return 0, dict(live_status=0 if q['room_id'].endswith('07') else 1, playurl_info=dict(playurl=dict(g_qn_desc=names, stream=[dict(protocol_name='http_stream', format=[dict(format_name='flv', codec=codecs)])])))


import base64, hashlib, struct, zlib
def packet(op, body, version=0): body = body if isinstance(body, bytes) else json.dumps(body).encode(); return struct.pack('>IHHII', 16 + len(body), 16, version, op, 1) + body
# 直播弹幕的那条连接：握手、认钥匙、发几种消息（压过的和没压过的）
def chatting(self):
    key = base64.b64encode(hashlib.sha1((self.headers['Sec-WebSocket-Key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').encode()).digest()).decode()
    self.wfile.write(f'HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: {key}\r\n\r\n'.encode())
    def take():
        a, b = self.rfile.read(2); size = b & 127
        if size == 126: size = struct.unpack('>H', self.rfile.read(2))[0]
        if not b & 128: trouble.append('客户端发的帧要打乱')
        mask = self.rfile.read(4); return bytes(c ^ mask[i & 3] for i, c in enumerate(self.rfile.read(size)))
    def give(data): self.wfile.write(bytes([0x82]) + (bytes([len(data)]) if len(data) < 126 else b'\x7e' + struct.pack('>H', len(data))) + data); self.wfile.flush()
    hello = json.loads(take()[16:]); asked.append(dict(hello, chat=1))
    if hello['key'] != 'key-1': trouble.append('钥匙不对')
    give(packet(8, dict(code=0)))
    say = lambda i, who='观众', text=None, **k: dict(cmd='DANMU_MSG', info=[[0, k.get('mode', 1), 25, 0xffcc00 if i % 3 == 0 else 0xffffff, 0, 0, 0, '', 0, 0, 0, '', 0, '{}', '{}', dict(user=dict(base=dict(face='')), extra=json.dumps(dict(emots={w: dict(emoji=w, descript=w, url=f'http://127.0.0.1:{self.server.server_port}/pic/cover-dog.png', width=20, height=20) for w in k.get('faces', ())})))], text or f'第 {i} 条直播弹幕', [100 + i, f'{who}{i}', int(k.get('host', 0))], [21, '粉丝牌', '主播甲', 6, 0x5866c7] if i % 2 else [], [], [], 0, 0])
    try:
        give(packet(5, zlib.compress(b''.join(packet(5, say(i)) for i in range(30))), 2))
        give(packet(5, dict(cmd='SEND_GIFT', data=dict(uname='送礼的', uid=9, action='投喂', giftName='小花花', num=5)))); give(packet(5, dict(cmd='SUPER_CHAT_MESSAGE', data=dict(id=78, time=60, uid=8, price=30, message='醒目留言的内容 <b>', background_bottom_color='#2A60B2', user_info=dict(uname='有钱人', face='')))))
        give(packet(5, dict(cmd='WATCHED_CHANGE', data=dict(text_large='1.2万人看过')))); give(packet(5, dict(cmd='LIKE_INFO_V3_UPDATE', data=dict(click_count=157000)))); give(packet(5, dict(cmd='ONLINE_RANK_COUNT', data=dict(count=4321)))); give(packet(5, dict(cmd='INTERACT_WORD', data=dict(msg_type=1, uname='刚进来的', uid=7))))
        for i in range(30, 400):
            time.sleep(.12)
            if i in fireworks: give(packet(5, fireworks[i]))
            give(packet(5, say(i, '主播' if i % 10 == 0 else '观众', '冻大果[dog]没打过瘾[dog][没这个]' if i % 4 == 1 else None, host=i % 10 == 0, faces=['[dog]'] if i % 4 == 1 else ())))
    except OSError: pass


def shelf(path, q, host, who):
    if path in ('/x/web-interface/history/cursor', '/x/web-interface/history/search', '/x/v2/history/shadow', '/x/v2/history/toview/web') and not who: return -101, None
    noon = time.mktime(time.localtime()[:3] + (0, 0, 0, 0, 0, -1))
    if path == '/x/v2/history/shadow': return 0, False
    if path.startswith('/x/web-interface/history/'):
        def one(n):
            at = noon + 60 * (5 - n) if n < 5 else noon - 3600 * (n - 4) if n < 11 else noon - 86400 * (n - 9)
            kind = 'pgc' if n == 0 else 'live' if n % 9 == 4 else 'article' if n % 9 == 7 else 'archive'
            r = dict(title=f'历史 {n}，标题长一点看看两行以后怎么省略掉再长一点' if n % 2 else f'历史 {n}', long_title='', cover=host + f'cover-{n}.png', covers=None, uri='', history=dict(oid=10000 + n, epid=5, bvid=bv(n) if kind == 'archive' else '', page=1, cid=20000 + n, business=kind, dt=(2, 1, 4, 33)[n % 4]), videos=1, author_name=f'UP 主 {n}', author_mid=20 + n, view_at=int(at), progress=-1 if n % 5 == 3 else 30 + n, badge='', show_title='', duration=100 + n, total=0, new_desc='', is_finish=0, kid=10000 + n, tag_name='', live_status=0)
            if kind == 'pgc': r.update(badge='番剧', author_name='', show_title='第13话 这一话的名字也不短', new_desc='全13话', uri='https://www.bilibili.com/bangumi/play/ep5')
            if kind == 'live': r.update(badge='直播中' if n % 2 else '未开播', live_status=n % 2, tag_name='单机游戏')
            if kind == 'article': r.update(badge='专栏', cover='', covers=[host + f'cover-{n}.png'])
            return r
        every = [one(n) for n in range(60) if 10000 + n not in wiped]; kind = q.get('type') or q.get('business') or 'all'
        if kind != 'all': every = [r for r in every if r['history']['business'] == kind or (kind == 'archive' and r['history']['business'] == 'pgc')]
        if path.endswith('search'):
            if q.get('keyword'): every = [r for r in every if q['keyword'] in r['title']]
            if int(q.get('add_time_start') or 0): every = [r for r in every if r['view_at'] >= int(q['add_time_start'])]
            if int(q.get('add_time_end') or 0): every = [r for r in every if r['view_at'] <= int(q['add_time_end'])]
            if int(q.get('device_type') or 0): every = [r for r in every if r['history']['dt'] == {1: 2, 2: 1, 3: 4, 4: 33}[int(q['device_type'])]]
            asked.append(q); k = (int(q['pn']) - 1) * 20; return 0, dict(list=every[k:k + 20], has_more=k + 20 < len(every), page=dict(pn=int(q['pn']), total=len(every)))
        top = int(q.get('view_at') or 0); every = [r for r in every if not top or r['view_at'] < top][:20]
        return 0, dict(cursor=dict(max=every[-1]['kid'] if every else 0, view_at=every[-1]['view_at'] if every else 0, business=every[-1]['history']['business'] if every else '', ps=20), tab=[], list=every)
    if path == '/x/v2/history/toview/web':
        asked.append(q)
        every = [dict(aid=11000 + n, bvid=bv(n), cid=20000 + n, pic=host + f'cover-{n}.png', title=f'稍后 {n}' + '，标题长一点看看两行以后怎么省略掉再长一点' * (n % 2), pubdate=int(noon) - n * 40 * 86400, duration=100 + n * 400, state=-4 if n == 3 else 0, owner=dict(mid=20 + n, name=f'UP 主 {n}'), stat=dict(view=12345 * n, danmaku=33 * n), progress=-1 if n % 6 == 5 else 50 if n % 6 == 2 else 0, add_at=int(noon) - n * 3600, uri='', viewed=n % 6 == 5, is_pgc=False) for n in range(45) if 11000 + n not in wiped]
        if q.get('viewed') == '2': every = [v for v in every if v['progress'] != -1]
        if q.get('key'): every = [v for v in every if q['key'] in v['title']]
        if q.get('arc_min_duration') or q.get('arc_max_duration'): every = [v for v in every if int(q.get('arc_min_duration') or 0) <= v['duration'] <= int(q.get('arc_max_duration') or 10 ** 9)]
        if q.get('asc') == '1': every.reverse()
        count = len(every)
        if 'pn' in q: k = (int(q['pn']) - 1) * 20; every = every[k:k + 20]
        return 0, dict(count=count, list=every)


class Fake(http.server.BaseHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'
    def log_message(self, *a): pass
    def handle(self):
        # 窗口关掉时没读完的连接会断开，不算错
        try: super().handle()
        except OSError: pass
    def do_GET(self):
        url = urllib.parse.urlsplit(self.path); q = dict(urllib.parse.parse_qsl(url.query)); path = url.path; extra = []
        jar = dict(c.split('=', 1) for c in (self.headers.get('Cookie') or '').split('; ') if '=' in c)
        seen.append(path)
        if not path.startswith('/updates/') and re.search('bili-?space', self.headers.get('User-Agent', ''), re.I): trouble.append('请求头带了软件名')
        if path == '/sub': return chatting(self)
        if path.endswith('.m4s'): return self.send_error(404) if path.split('/')[1] in broken or not (work / path.split('/')[-1]).exists() else self.clip(work / path.split('/')[-1])
        if path == '/clip.mp4': return self.clip() if movie.exists() else self.send_error(404)
        if path == '/fx.mp4': return self.clip(work / 'fx.mp4')
        if path == '/fx.json': return self.reply(json.dumps(dict(info=dict(v=2, f=60, fps=30, w=720, h=1280, videoW=1088, videoH=1280, rgbFrame=[0, 0, 720, 1280], aFrame=[724, 0, 360, 640]))).encode(), 'application/json')
        if path.startswith('/v2/skip/') or path == '/api/skipSegments':
            if jar or self.headers.get('Referer'): trouble.append('查恰饭带了 Cookie 或来路')
            asked.append(dict(skip=path, **q))
            if path.startswith('/api/'): return self.reply(json.dumps([dict(actionType='skip', category='selfpromo', cid='20001', segment=[14, 19], UUID='u'), dict(actionType='skip', category='sponsor', cid='20001', segment=[2, 30], UUID='v')]).encode(), 'application/json')
            if path[9:] != hashlib.sha256(bv(1).encode()).hexdigest()[:4]: return self.reply(b'{"videos":{}}', 'application/json')
            return self.reply(json.dumps(dict(videos={bv(1): [dict(id=1, priority=1, cid='999', s=[[1, 30, '别的分 P']]), dict(id=2, priority=1, cid='20001', s=[[3, 5, '旧的']]), dict(id=3, priority=5, cid=20001, s=[[2, 9, '某品牌'], [5, 5.2, '太短']])], 'BV1zzzzzzzzz': [dict(s=[[0, 99]])]})).encode(), 'application/json')
        if path == '/one.webmask':
            body = webmask(); a, b = (self.headers.get('Range') or 'bytes=0-').split('=')[1].split('-'); part = body[int(a):int(b) + 1 if b else None]
            self.send_response(206); self.send_header('Content-Range', f'bytes {a}-{b}/{len(body)}'); self.send_header('Content-Length', str(len(part))); self.end_headers(); return self.wfile.write(part)
        if path == '/x/web-interface/elec/show': return self.reply(json.dumps(dict(code=0, data=dict(show_info=dict(show=bool(powered), jump_url_web='https://member.bilibili.com/mall/upower-pay?mid=1'), total_count=54245))).encode(), 'application/json')
        if path == '/x/v2/dm/web/view': return self.reply(b''.join(b'\x32' + bytes([len(u)]) + u for u in [f'http://127.0.0.1:{self.server.server_port}/special.bin'.encode()] * bool(special)), 'application/octet-stream')
        if path == '/special.bin': return self.reply(danmaku([(1, 7, 0xFFFFFF, json.dumps(['0.2', '0.3', '1-1', '9', '高级弹幕', '0', '0', '0.7', '0.6', '4000', '0', '1', '黑体', '1']))], 900001), 'application/octet-stream')
        if path == '/x/v2/dm/web/history/seg.so': return self.reply(danmaku([(t, 1, 0xFFFFFF, f'{q["date"]} 的第 {t} 条') for t in range(12)]), 'application/octet-stream')
        if path == '/x/v2/dm/web/seg.so' and scary: return self.reply(danmaku([(at, 1, 0xFFFFFF, text) for at, text in scary] if q['segment_index'] == '1' else []), 'application/octet-stream')
        if path == '/x/v2/dm/web/seg.so': return self.reply(danmaku([(t / 4, 1 if t % 5 else 5, 0xFFFFFF if t % 3 else 0xE02020, f'第 {t} 条弹幕') for t in range(160)] + scripts) if q['segment_index'] == '1' else b'', 'application/octet-stream')
        if path.startswith('/pic/') and path.endswith('.gif'):
            out = io.BytesIO(); shots = [Image.new('RGB', (1600, 1000), c) for c in ('#e33', '#3b3', '#33e', '#ee3')]; [ImageDraw.Draw(im).ellipse((100 + i * 300, 300, 500 + i * 300, 700), 'white') for i, im in enumerate(shots)]
            shots[0].save(out, 'GIF', save_all=True, append_images=shots[1:], duration=120, loop=0); return self.reply(out.getvalue(), 'image/gif')
        if path.startswith('/pic/'):
            if jar: trouble.append('图片请求带了 Cookie')
            return self.reply(art(path[5:-4]), 'image/png')
        if path == '/main/suggest':
            asked.append(q); word = q['term']; body = dict(code=0, result=dict(tag=[] if word.startswith('没有') else [dict(value=f'{word}{x}', term=f'{word}{x}') for x in ('', '报告', '音乐', '大结局', '女角色', '七', '八', '九', '十', '十一')]))
            return self.send_error(500) if word.startswith('坏') else self.reply(json.dumps(body).encode(), 'application/json')
        host = f'http://127.0.0.1:{self.server.server_port}/pic/'
        who = jar.get('DedeUserID'); who = who if who in people and jar.get('SESSDATA') == people[who]['secret'] and who not in dead else None
        me = people.get(who, {}); code, data = 0, {}
        if path.startswith('/node/'): return node(self, path)
        if path.startswith('/probe/'):
            time.sleep(probes.get(path[7:], .4)); return self.reply(b'', 'text/plain')
        if path == '/subtitle.json': return self.reply(json.dumps(dict(body=[{'from': 1.5, 'to': 3.25, 'content': '第一句'}, {'from': 61, 'to': 3725.5, 'content': '第二句'}])).encode(), 'application/json')
        if path == '/news': return self.reply(json.dumps(dict(items=told)).encode(), 'application/json') if told is not None else self.send_error(500)
        if path.startswith('/updates/remaster-'): return self.reply(json.dumps(owned[0]).encode(), 'application/json') if owned else self.send_error(404)
        if path.startswith('/updates/'):
            if self.headers.get('Cookie'): trouble.append('更新带了 Cookie')
            if path.endswith('.json'):
                one = manifests[0]['site.json spare.json'.split().index(path[9:])]; self.server.checks = getattr(self.server, 'checks', 0) + 1
                if self.server.checks % 2 == 0 and len(manifests) > 1: manifests.pop(0)
                return self.send_error(503) if one is None else self.reply(json.dumps(one).encode(), 'application/json')
            body = setups[path[9:]]; at = int((self.headers.get('Range') or 'bytes=0-').split('=')[1].split('-')[0]); ranges.append(at)
            self.send_response(206 if at else 200); at and self.send_header('Content-Range', f'bytes {at}-{len(body) - 1}/{len(body)}'); self.send_header('Content-Length', str(len(body) - at)); self.end_headers()
            stop = cuts.pop(0) if cuts else len(body); self.wfile.write(body[at:max(at, stop)]); self.close_connection = True; return
        if path == '/gt.js': return self.reply(GEE.encode(), 'text/javascript')
        if path == '/x/recaptcha/img': return self.reply(art('cover-code'), 'image/png')
        if path in ('/risk', '/pc/risk'):
            if 'buvid3' not in jar: trouble.append('手机验证那一页没带访客 Cookie')
            return self.reply('<meta charset=utf-8><body style="font:16px sans-serif">手机验证 <b id=wide></b><script>setInterval(()=>wide.textContent=innerWidth+" "+matchMedia("(prefers-color-scheme:dark)").matches,50)</script><br><a id=out href="https://example.com/">外面</a> <a id=go href="/risk/done">确定</a>'.encode(), 'text/html')
        if path == '/login': return self.reply('<meta charset=utf-8><body>登录页<script>setTimeout(()=>{for(const k of ["wechat","qq","weibo","google","facebook"]){const i=document.createElement("div");i.className="sns__item";i.innerHTML="<i class=sns__icon--"+k+">"+k+"</i>";i.onclick=()=>location.href="/sns/"+k;document.body.append(i)}},300)</script>'.encode(), 'text/html')
        if path.startswith('/sns/'): return self.reply(f'<meta charset=utf-8><title>{path[5:]}</title><body style="font:20px sans-serif">用 {path[5:]} 扫一扫 <a id=go href=/risk/done>扫好了</a> <a id=bad href="https://example.com/">外面</a>'.encode(), 'text/html')
        if path.startswith('/site/'):
            sited.append((path, self.headers.get('Cookie') or ''))
            return self.reply(f'<meta charset=utf-8><title>网页 {path[6:]}</title><body style="margin:0;font:20px sans-serif;background:#cfe8ff;height:3000px">网页 {path[6:]} <a id=next href=/site/second>下一页</a> <a id=pop target=_blank href=/site/popped>新窗口</a> <a id=film href=/video/BV1000000003>视频</a> <a id=far href="https://example.com/x">别的网站</a>'.encode(), 'text/html')
        if path == '/risk/done':
            self.send_response(302); [self.send_header('Set-Cookie', line) for line in badge('1001')]; self.send_header('Location', 'https://www.bilibili.com/'); self.send_header('Content-Length', '0'); return self.end_headers()
        if path == '/x/passport-login/captcha':
            if captcha == 'none': return self.reply(json.dumps(dict(code=-412, message='请求被拦截')).encode(), 'application/json')
            return self.reply(json.dumps(dict(code=0, data=dict(type=captcha, token='tok', geetest=dict(gt='gt', challenge='ch'), tencent=dict(appid='')))).encode(), 'application/json')
        if path == '/x/passport-login/web/key':
            global lock
            lock = lock or lockpair(); return self.reply(json.dumps(dict(code=0, data=dict(hash='hash0123', key=lock[0]))).encode(), 'application/json')
        if path == '/x/passport-login/web/country': return self.reply(json.dumps(dict(code=0, data=dict(default={}, list=[dict(id=i, country_code=c, cname=n) for i, (c, n) in enumerate([('86', '中国大陆'), ('852', '中国香港特别行政区'), ('1', '美国'), ('1', '加拿大')] + [(str(200 + k), f'第 {k} 个很远很远的国家') for k in range(236)])]))).encode(), 'application/json')
        if path.endswith('/qrcode/generate'):
            key = f'{len(keys):032d}'; keys.append(0)
            data = dict(url=f'https://account.bilibili.com/h5/account-h5/auth/scan-web?navhide=1&callback=close&qrcode_key={key}&from=', qrcode_key=key)
            if plays[int(key)] == ['bad']: code, data = -500, None
        elif path.endswith('/qrcode/poll'):
            n = int(q['qrcode_key']); step = plays[n][min(keys[n], len(plays[n]) - 1)]; keys[n] += 1
            if isinstance(step, tuple):
                extra = [f'SESSDATA={people[step[1]]["secret"]}; Path=/; HttpOnly; Expires=Fri, 01 Jan 2038 00:00:00 GMT', f'DedeUserID={step[1]}; Path=/; Expires=Fri, 01 Jan 2038 00:00:00 GMT', 'bili_jct=abc; Path=/']; step = 0
            data = dict(code=step, message='', url='', refresh_token='')
        elif path == '/x/web-interface/nav':
            if not who: code, data = -101, dict(isLogin=False, wbi_img=dict(img_url=f'https://i0.hdslb.com/bfs/wbi/{IMG}.png', sub_url=f'https://i0.hdslb.com/bfs/wbi/{SUB}.png'))
            else: data = dict(isLogin=True, mid=int(who), uname=me['name'], face=host + f'face-{who}.png', level_info=dict(current_level=me['level']), wbi_img=dict(img_url=f'https://i0.hdslb.com/bfs/wbi/{IMG}.png', sub_url=f'https://i0.hdslb.com/bfs/wbi/{SUB}.png'),
                              vip=dict(type=2 if me['vip'] else 0, status=int(me['vip']), label=dict(text='年度大会员'), avatar_subscript=1), pendant=dict(image=host + 'frame-1.png' if me['vip'] else ''))
        elif path == '/':
            self.send_response(302); self.send_header('Location', '/index'); self.send_header('Content-Length', '0')
            for name in ('buvid3=VISITOR-1infoc', 'b_nut=100'): self.send_header('Set-Cookie', name + '; Path=/; Expires=Fri, 01 Jan 2038 00:00:00 GMT')
            self.end_headers(); return
        elif got := show(path, q, host, who) or aisle(path, q, host) or paper(path, q, host, who) or booth(path, q, host, who): code, data = got
        elif spacing and (got := den(path, q, host, who) or plaza(path, q, host, who) or shelf(path, q, host, who) or mail(path, q, host, who)): code, data = got
        elif (home := self.home(path, q, jar, who, host)): code, data = home
        elif not who: code, data = -101, None
        elif path == '/x/web-interface/nav/stat': data = dict(follower=742 if who == '1001' else 0, following=9, dynamic_count=3)
        elif path == '/x/space/upstat': data = dict(likes=11482)
        elif path == '/x/space/wbi/acc/info':
            order = [46, 47, 18, 2, 53, 8, 23, 32, 15, 50, 10, 31, 58, 3, 45, 35, 27, 43, 5, 49, 33, 9, 42, 19, 29, 28, 14, 39, 12, 38, 41, 13]
            key = ''.join((IMG + SUB)[i] for i in order); rid = q.pop('w_rid', '')
            if rid != hashlib.md5((urllib.parse.urlencode(sorted(q.items())) + key).encode()).hexdigest(): trouble.append('签名不对')
            data = dict(mid=int(who), top_photo_v2=dict(l_200h_img=host + 'banner-1.png') if who == '1001' else {})
        elif path.endswith('/msgfeed/unread'): data = dict(reply=3, at=1, like=120, recv_like=0, recv_reply=0, sys_msg=1) if who == '1001' else dict(sys_msg=2)
        elif path.endswith('/single_unread'): data = dict(follow_unread=0, unfollow_unread=2 if who == '1001' else 0)
        elif path == '/x/v3/fav/folder/created/list-all':
            if q.get('up_mid') != who: trouble.append('收藏夹读错了人')
            data = dict(list=[dict(id=11, fav_state=0, title='默认收藏夹', media_count=23), dict(id=12, title='一个名字很长很长的收藏夹', media_count=0)]) if who == '1001' else dict(list=[])
        elif path == '/x/v3/fav/resource/list':
            first = (int(q['pn']) - 1) * 20; many = [] if q['media_id'] == '12' else range(first, min(23, first + 20))
            data = dict(medias=[dict(bvid=f'BV1xx411c7{i:02d}'[:12], attr=int(i == 2), title=f'第 {i + 1} 个视频，标题写得长一点看看两行以后怎么省略，再长一点点' if i % 3 else f'短标题 {i + 1}', cover=host + f'cover-{i}.png', upper=dict(name='某个 UP 主')) for i in many], has_more=q['pn'] == '1' and q['media_id'] == '11')
        elif path not in ('/x/space/myinfo', '/x/space/v2/myinfo', '/x/web-interface/card'): trouble.append('没见过的接口 ' + path)
        self.reply(json.dumps(dict(code=code, message='', data=data)).encode(), 'application/json', extra)
    # 短链接：只问它指向哪
    def do_HEAD(self):
        path = urllib.parse.urlsplit(self.path).path; seen.append(path); to = shorts.get(path[5:])
        if self.headers.get('Cookie'): trouble.append('短链接带了 Cookie')
        self.send_response(302 if to else 404); to and self.send_header('Location', to); self.send_header('Content-Length', '0'); self.end_headers()

    def do_POST(self):
        path = urllib.parse.urlsplit(self.path).path; raw = self.rfile.read(int(self.headers.get('Content-Length') or 0)); seen.append(path)
        if path == '/x/dynamic/feed/draw/upload_bfs':
            uploads.append(raw); time.sleep(.2)
            return self.reply(json.dumps(dict(code=0, data=dict(image_url=f'http://127.0.0.1:{self.server.server_port}/pic/cover-up{len(uploads)}.png', image_width=640, image_height=360, img_size=12.5))).encode(), 'application/json')
        raw = raw.decode()
        if path == '/feedback':
            notes.append(json.loads(raw)); code = answers.pop(0) if answers else 200
            self.send_response(code); self.send_header('Content-Length', '0'); self.end_headers(); return
        if path.startswith('/x/passport-login/web/'):
            body, extra = door(path, dict(urllib.parse.parse_qsl(raw, keep_blank_values=True)), f'http://127.0.0.1:{self.server.server_port}/pic/')
            return self.reply(json.dumps(body).encode(), 'application/json', extra)
        jar = dict(c.split('=', 1) for c in (self.headers.get('Cookie') or '').split('; ') if '=' in c)
        if path.startswith(('/x/dynamic/feed/dyn/thumb', '/x/dynamic/feed/create', '/x/dynamic/feed/operate', '/x/dynamic/feed/space', '/x/dynamic/feed/reserve', '/x/vote/')):
            if f"csrf={jar.get('bili_jct')}" not in self.path: trouble.append('没带校验码 ' + path)
            posts.append((path, json.loads(raw)))
            if path.endswith('create/dyn'): pushed.append(1)
            return self.reply(json.dumps(dict(code=0, data=dict(dyn_id_str='6666') if path.endswith('create/dyn') else dict(vote_id=7788) if path == '/x/vote/create' else dict(final_btn_status=2, desc_update='1092人预约', toast='预约成功') if 'reserve' in path else {})).encode(), 'application/json')
        if path.endswith('MainStation/Feed'): data = dict(list=[dict(comic_id=9, title='某个漫画', horizontal_cover=f'http://127.0.0.1:{self.server.server_port}/pic/cover-m.png', is_finish=0, last_short_title='1283', style=['现代'])])
        else:
            form = dict(urllib.parse.parse_qsl(raw, keep_blank_values=True)); posts.append((path, form)); data = {}
            if '/revenue/v2/gift/' in path:
                # 真的 B站：参数在网址上、要签名、receive_users 里的 uid 是数字，不对就回「服务器错误」
                asked = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(self.path).query, keep_blank_values=True)); form.update(asked)
                who_ = json.loads(asked.get('receive_users') or '[]')
                if not asked.get('w_rid') or not asked.get('wts') or not who_ or type(who_[0]['uid']) is not int: return self.reply(json.dumps(dict(code=-500, message='服务器错误', data=None)).encode(), 'application/json')
            if path == '/x/space/topphoto/upload' and jar.get('DedeUserID') == '1002': return self.reply(json.dumps(dict(code=61001, message='需要大会员')).encode(), 'application/json')
            if path == '/x/relation/modify' and form.get('act') == '6': freed.add(form['fid'])
            if path == '/x/relation/tag/create': tags[502] = form['tag']
            if path == '/x/relation/tag/update': tags[int(form['tagid'])] = form['name']
            if path == '/x/relation/tag/del': tags.pop(int(form['tagid']))
            if path == '/x/space/top/arc/set': topped[:] = [int(form['aid']) - 10000]
            if path == '/x/space/top/arc/cancel': topped.clear()
            if path == '/x/note/add': noted.update(id=777, content=form['content']); data = dict(note_id=777)
            if path == '/x/new-reserve/up/reserve/create': data = dict(sid=3344)
            if path.endswith('/create_lottery'): data = dict(lottery_id=5566)
            if form.get('csrf') != jar.get('bili_jct') or not form.get('csrf'): trouble.append('没带校验码 ' + path)
            if path == '/x/v2/reply/add': data = dict(success_toast='发布成功', reply=remark(700000 + len(posts), form['message'], int(jar.get('DedeUserID') or 0), int(form['root']), int(form['parent'])))
            if path == '/web_im/v1/web_im/send_msg':
                query = dict(urllib.parse.parse_qsl(urllib.parse.urlsplit(self.path).query)); one = {k[4:-1]: v for k, v in form.items() if k.startswith('msg[')}
                if not query.get('w_rid') or query.get('w_dev_id') != one['dev_id'] or form.get('csrf_token') != form['csrf']: trouble.append('私信没签名')
                if '发不出去' in one['content']: return self.reply(json.dumps(dict(code=21026, message='不能发给这个人', data={})).encode(), 'application/json')
                n = len(mails); data = dict(msg_key=KEY + 200 + n)
                if one['msg_type'] != '5': mails.append(dict(sender_uid=int(one['sender_uid']), receiver_id=int(one['receiver_id']), receiver_type=1, msg_type=int(one['msg_type']), content=one['content'], msg_seqno=n + 1, timestamp=int(time.time()), msg_key=KEY + 200 + n, msg_status=0, notify_code=''))
            if path.endswith('/set_top'): (tops.discard if form['op_type'] == '1' else tops.add)(int(form['talker_id']))
            if path.endswith('/set_msg_dnd'): (quiets.add if form['setting'] == '1' else quiets.discard)(int(form['dnd_uid']))
            if path in ('/pgc/web/follow/add', '/pgc/web/follow/del'): chased[form['season_id']] = 2 if path.endswith('add') else 0; data = dict(toast='自定义提示')
            if path == '/pgc/web/follow/status/update': chased[form['season_id']] = int(form['status'])
            if path == '/pgc/season/episode/like/triple': data = dict(like=1, coin=1, favorite=1)
            if path == '/x/msgfeed/del': gone.add(int(form['id']))
            if path.endswith('gift/sendGoldMultiUser'):
                cost = int(form['price']) * int(form['gift_num'])
                if cost > purse[0]: return self.reply(json.dumps(dict(code=200013, message='余额不足', data=None)).encode(), 'application/json')
                purse[0] -= cost
            if path.endswith('order/createOrder'):
                if int(form['pay_gold']) > purse[0]: return self.reply(json.dumps(dict(code=1300012, message='余额不足', data=None)).encode(), 'application/json')
                purse[0] -= int(form['pay_gold']); data = dict(order_id='o1', status=2)
            if path.endswith('gift/sendBagMultiUser'): sack[0] -= int(form['gift_num'])
            if path.endswith('fansMedal/wear'): worn[0] = int(form['medal_id'])
            if path.endswith('fansMedal/take_off'): worn[0] = 0
            if path.endswith('/remove_session'): gone.add(int(form['talker_id']))
            if path.endswith('add_block_word'): words.append(form['content'])
            if path.endswith('del_block_word'): words.remove(form['content'])
            if path == '/x/web-interface/archive/like/triple': data = dict(like=True, coin=True, fav=True, multiply=2)
            if path == '/x/web-interface/coin/add': data = dict(like=form.get('select_like') == '1')
            if path == '/x/v3/fav/folder/add': data = dict(id=99)
            if path == '/x/v2/history/delete': wiped.update(int(k.rsplit('_', 1)[1]) for k in form['kid'].split(','))
            if path in ('/x/v2/history/toview/v2/dels', '/x/v2/history/toview/move'): wiped.update(int(k) for k in form['resources'].split(','))
            if path == '/x/v2/history/clear' and form['business'] == '': wiped.update(range(10000, 10060))
        self.reply(json.dumps(dict(code=0, message='', data=data)).encode(), 'application/json')

    # ---- 首页
    def home(self, path, q, jar, who, host):
        now = int(time.time())
        if path == '/x/web-show/page/header/v2': return 0, dict(pic=host + 'banner-2.png', is_split_layer=0)
        if path == '/x/web-interface/index/top/feed/rcmd':
            if 'buvid3' not in jar: trouble.append(f'推荐没带访客 Cookie，只有 {sorted(jar)}，前面是 {seen[-6:]}')
            if down: return -412, None
            first = (pages.setdefault(q['fresh_idx'], len(pages))) * 12
            return 0, dict(item=[video(first + i, host) for i in range(12)])
        if path == '/x/web-interface/index/ogv/rcmd':
            if 'buvid3' not in jar: return -400, None
            return 0, dict(items=[dict(season_id=70 + i, title=f'第 {q["season_type"]} 类的第 {i} 部', cover=host + f'cover-s{i}.png', owner=dict(name='哔哩哔哩番剧'), stat=dict(view=308000), rcmd_reason=dict(content='某一季' if i % 2 else '')) for i in range(5)])
        if path == '/xlive/web-interface/v1/webMain/getMoreRecList': return 0, dict(recommend_room_list=[dict(roomid=500 + i, title='一个直播间，标题也写长一点看看怎么折行', cover=host + f'cover-l{i}.png', uname='主播', area_v2_name='单机游戏', online=1, watched_show=dict(num=5156)) for i in range(6)])
        if path == '/pugv/app/web/floor/switch': return 0, dict(season=[dict(id=61, title='一门课', cover=host + 'cover-k.png', play=15769036, up_name='老师')])
        if path == '/x/web-interface/history/cursor': return 0, dict(list=[dict(history=dict(bvid=bv(1)), progress=-1, duration=100, view_at=now), dict(history=dict(bvid=bv(2)), progress=5, duration=500, view_at=now)], cursor=dict(max=0, view_at=0))
        if path == '/x/relation/stat': return 0, dict(follower=int(q['vmid']) * 100)
        if path == '/x/player/playurl' and saving: saving['asks'] = saving.get('asks', 0) + 1; return 0, saving['data']
        if path == '/x/player/wbi/v2' and saving: return 0, dict(subtitle=dict(subtitles=[dict(lan='zh', lan_doc='中文（自动生成）', subtitle_url=host.replace('/pic/', '/subtitle.json'))]))
        if path == '/x/player/playurl' and q.get('fnval') != '1':
            played.append(q['bvid'])
            base = host.replace('/pic/', '')
            one = lambda name: dict(baseUrl=f'{base}/one/{name}.m4s', backupUrl=[f'{base}/two/{name}.m4s'])
            if q['cid'] == '404': return -404, None
            return 0, dict(quality=80, support_formats=[dict(quality=n, new_description=str(n), need_vip=n == 120) for n in (120, 80, 32)], dash=dict(video=[dict(id=n, codecs='avc1.64001F', bandwidth=1000, **one(str(n))) for n in ((80, 32) if who else (32,))], audio=[dict(id=30280, bandwidth=100, **one('a'))]))
        if path == '/x/web-interface/view/detail':
            n = int(q['bvid'][3:]); stat = dict(view=123456, danmaku=789, like=1000, coin=20, favorite=30, share=4)
            near = [dict(bvid=bv(n + 100 + i), aid=10100 + n + i, cid=20100 + n + i, title=f'推荐的第 {i} 个，标题写得长一点看看会不会折成两行', pic=host + f'cover-r{i}.png', duration=100 + i, owner=dict(name='别的 UP', mid=600 + i % 3), stat=dict(view=50000, danmaku=3)) for i in range(12)]
            view = dict(bvid=q['bvid'], aid=10000 + n, cid=20000 + n, title=f'第 {n} 个视频的完整标题', pic=host + f'cover-{n}.png', pubdate=int(time.time()) - 90000, desc='简介第一行\n简介第二行', duration=40, owner=dict(mid=n + 1, name=f'UP 主 {n}'), stat=stat, rights=dict(no_reprint=1), copyright=2 if n % 12 == 4 else 1, pages=[dict(cid=20000 + n, page=1, part='正片', duration=40)] + ([dict(cid=30000 + n, page=2, part='花絮', duration=40)] if n % 12 == 1 else []))
            if wordy: view.update(desc=wordy[0], desc_v2=[dict(raw_text=wordy[0], type=1, biz_id=0), dict(raw_text='某个人', type=2, biz_id=77), dict(raw_text='\n第六行', type=1, biz_id=0)])
            if n % 12 == 5: view.update(redirect_url='https://www.bilibili.com/bangumi/play/ep705001', cid=404)
            return 0, dict(View=view, Card=dict(card=dict(mid=str(n + 1), name=f'UP 主 {n}', face=host + 'face-u.png', sign='个性签名', vip=dict(status=1), pendant={}), follower=867000), Tags=[dict(tag_name=t) for t in ('游戏', '测试标签')], Related=near)
        if path == '/x/v2/reply/wbi/main':
            asked.append(q)
            if not q.get('w_rid'): trouble.append('评论没有签名')
            if q['oid'] == '10003': return 12002, None
            page = int(json.loads(q['pagination_str'])['offset'] or 0)
            if not who and page: trouble.append('没登录不该要第二页')
            rows = [remark(1000 + page * 20 + i, mode=q['mode']) for i in range(20 if who else 3)]
            cursor = dict(all_count=47, is_end=page == 2 or not who, pagination_reply=dict(next_offset=str(page + 1)) if page < 2 and who else {})
            return 0, dict(cursor=cursor, replies=rows, top_replies=[] if page else [remark(999)], control=dict(root_input_text='这里需要一条评论', child_input_text='回复点什么'))
        if path == '/x/v2/reply/reply':
            page = int(q['pn']); return 0, dict(page=dict(num=page, size=10, count=23), replies=family(int(q['root']), range((page - 1) * 10, min(23, page * 10))))
        if path == '/x/emote/user/panel/web' or path == '/x/emote/package': return 0, dict(packages=[dict(id=1, text='小黄脸', type=1, url=host + 'cover-e.png', emote=[dict(text=f'[表情{i}]', url=host + f'cover-e{i}.png', meta=dict(size=1)) for i in range(60)]), dict(id=4, text='颜文字', type=4, url=host + 'cover-k.png', emote=[dict(text='(⌒▽⌒)', url='(⌒▽⌒)', meta=dict(size=1))])])
        if path == '/x/web-interface/coin/today/exp': return 0, 20
        if path == '/x/player/v2/ai/subtitle/search/stat': return 0, dict(subtitle_url=host.replace('/pic/', '/subtitle.json'))
        if path == '/x/player/videoshot': return 0, dict(image=[host + 'cover-shot.png'], img_x_len=10, img_y_len=10, index=[0, 0, 5, 10, 15, 20])
        if path == '/x/player/online/total': return 0, dict(total='252')
        if path == '/x/player/wbi/v2':
            if not q.get('w_rid'): trouble.append('播放信息没有签名')
            if captioned: return 0, dict(subtitle=dict(subtitles=[dict(lan='ai-en', lan_doc='英语（自动生成）', subtitle_url=''), dict(lan='zh-CN', lan_doc='中文', subtitle_url=host.replace('/pic/', '/subtitle.json'))]))
            return 0, dict(last_play_cid=int(q['cid']), last_play_time=resume * 1000, **(dict(dm_mask=dict(cid=int(q['cid']), fps=25, mask_url=host.replace('/pic/', '/one.webmask'))) if shaded else {}))
        if path == '/x/v2/dm/history/index':
            if not who: return -101, None
            return 0, [q['month'] + '-01', q['month'] + '-02']
        if path == '/x/v2/reply/report/metadata': return 0, dict(can_delete=False)
        if path == '/x/v2/reply/at':
            if not who: return -101, None
            men = [dict(mid=300 + i, name=n, face=host + f'face-m{i}.png', fan=12000 * i) for i, n in enumerate(('小明', '小红', '大明星', '路人'))]
            return 0, dict(groups=[dict(group_name='最近联系', items=men[:1]), dict(group_name='我的关注', items=men)] if not q.get('keyword') else [dict(group_name='其他', items=[m for m in men if q['keyword'] in m['name']])])
        if path == '/x/web-interface/archive/relation': return 0, dict(like=False, coin=0, favorite=False, attention=False)
        if path == '/x/web-interface/wbi/search/square': return 0, dict(trending=dict(list=[]))
        if path.startswith('/x/web-interface/wbi/search/'): return finding(path, q, host, who)
        if path == '/x/relation/relations': return (0, {m: dict(attribute=2) for m in q['fids'].split(',') if m in ('5002', '6001')}) if who else (-101, None)
        if path == '/x/web-interface/view':
            n = int(q['bvid'][3:]) if q.get('bvid') else int(q['aid']) - 10000; return 0, dict(bvid=bv(n), aid=10000 + n, title=f'第 {n} 个', pages=[dict(page=p + 1, cid=20000 + n + p * 100) for p in range(3)])
        if path == '/x/player/pagelist': return 0, [dict(cid=20001, page=1)]
        if path == '/x/player/playurl': return 0, dict(durl=[dict(url=host.replace('/pic/', '/clip.mp4'))])
        # UP 更新通知：fresh 里每次给一份
        if path == '/x/polymer/web-dynamic/v1/feed/all' and fresh:
            list_ = fresh.pop(0) if len(fresh) > 1 else fresh[0]
            return 0, dict(items=[dict(modules=dict(module_author=dict(name=v['name'], face=host + 'face-1.png', pub_ts=v['ts']), module_dynamic=dict(major=dict(archive=dict(bvid=v['bvid'], title=v['title'], cover=host + 'cover-2.png'))))) for v in list_])
        if path == '/x/polymer/web-dynamic/v1/feed/all' and who:
            n = int(q.get('offset', 0)); return 0, dict(has_more=n < 1, offset=str(n + 1), items=[dict(modules=dict(module_author=dict(mid=5, name='关注的人', pub_ts=now - 7200), module_dynamic=dict(major=dict(archive=dict(aid='77', bvid=bv(800 + n * 20 + i), title=f'关注的投稿 {n}-{i}', cover=host + 'cover-f.png', duration_text='01:02:03', stat=dict(play='1.2万', danmaku='34')))))) for i in range(12)])

    def clip(self, file=None):
        body = (file or movie).read_bytes(); part = re.match(r'bytes=(\d+)-(\d*)', self.headers.get('Range') or 'bytes=0-')
        start = int(part[1]); end = min(int(part[2] or len(body) - 1), len(body) - 1)
        self.send_response(206); self.send_header('Content-Type', 'video/mp4'); self.send_header('Accept-Ranges', 'bytes'); self.send_header('Content-Range', f'bytes {start}-{end}/{len(body)}'); self.send_header('Content-Length', str(end - start + 1)); self.end_headers()
        try: self.wfile.write(body[start:end + 1])
        except OSError: pass

    def reply(self, body, kind, extra=()):
        self.send_response(200); self.send_header('Content-Type', kind); self.send_header('Content-Length', str(len(body)))
        for line in extra: self.send_header('Set-Cookie', line)
        self.end_headers(); self.wfile.write(body)


server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), Fake); threading.Thread(target=server.serve_forever, daemon=True).start()
env = dict(os.environ, QT_FORCE_STDERR_LOGGING='1', BILI_ANGLE=str(exe.parent) if (exe.parent / 'libEGL.dll').exists() else os.environ.get('BILI_ANGLE', r'D:\Dev\angle\electron-43.10.1-win32-x64'), BILI_MPV=str(exe.parent) if (exe.parent / 'libmpv-2.dll').exists() else os.environ.get('BILI_MPV', r'D:\Dev\mpv\mpv-dev-lgpl-x86_64-20261228-git-ec8b33a694'), BILI_MIRROR=f'http://127.0.0.1:{server.server_port}')
if exe.parent.name != 'dist': env['PATH'] = os.environ.get('BILI_QT', r'D:\Dev\Qt\6.12.1\msvc2022_64') + r'\bin;' + env['PATH']


def play(name, steps):
    (work / f'{name}.json').write_text(json.dumps(steps), 'utf-8')
    for _ in range(3):
        run = subprocess.run([str(exe), '--probe', str(work / f'{name}.json')], env=env, capture_output=True, timeout=80)
        lines = (run.stdout + run.stderr).decode('utf-8', 'replace').splitlines()
        (work / f'{name}.log').write_text('\n'.join(lines), encoding='utf-8')
        # 桌面美化 WacOS 往程序里塞的模块偶尔会在启动时崩，不是我们的问题，重来一次
        if run.returncode == 0 or not any('WacOS' in l for l in lines): break
        print('（WacOS 的模块崩了一次，重跑）')
    assert run.returncode == 0, (hex(run.returncode & 0xffffffff), lines[-30:])
    # 页面还没建完就换走了，Qt 会念叨几句，不是毛病
    lines = [l for l in lines if 'destroyed during incubation' not in l and not ('Cannot create delegate' in l and any('during incubation' in x for x in lines))]
    bad = [l for l in lines if not l.startswith(('pluginList ', 'pluginLog ', 'page: ')) and any(w in l for w in ('QObject::', 'qrc:', 'Error', '找不到', '调用失败', '崩溃'))]
    assert not bad, (sorted(set(bad)), [l for l in lines if l.startswith('report ')])
    return [json.loads(l.split(' ', 1)[1])['r'] for l in lines if l.startswith(('report ', 'whoState ', 'personalState ', 'codeState ', 'skinState ', 'tuneState ', 'feedbackState ', 'homeCards ', 'loginState ', 'pluginList ', 'pluginLog ', 'pluginSide ', 'stripState ', 'filmState ', 'dockState ', 'extraState ', 'greetState ', 'weekState ', 'aboutState ', 'frameState ', 'sayAll ', 'giftState ', 'marketState ', 'siteState ', 'newsState ', 'hdrState ', 'rushState ', 'rainList ', 'artState ', 'readState ', 'noteState ', 'mineState ', 'placeState ', 'barState ', 'splashState ', 'loadState ', 'saveState ', 'taskState ', 'nodeState ', 'spreadState ', 'reelList ', 'takePlugin ', 'graftCount ', 'doorState ', 'whereNow ', 'talkHtml ', 'updateState ', 'sheetState ', 'videoState ', 'talkState ', 'searchState ', 'spaceState ', 'momentsState ', 'historyState ', 'laterState ', 'inboxState ', 'headerState ', 'headerLine ', 'channelState ', 'zoneState ', 'opusState ', 'liveState ', 'reelState ', 'showState '))], {l.split(' ')[1]: [float(v) for v in l.split(' ')[2:]] for l in lines if l.startswith('where ')}


