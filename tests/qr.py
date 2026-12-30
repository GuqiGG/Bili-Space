"""从截图里读二维码。和程序里的编码器是两套独立的写法，用来互相验证。需要 PIL。"""
from PIL import Image

ECC = [0, 10, 16, 26, 18, 24, 16, 18, 22, 22, 26, 30, 22, 22, 24, 24]
BLOCKS = [0, 1, 1, 1, 2, 2, 4, 4, 4, 5, 5, 5, 8, 9, 9, 10]
MASKS = [lambda x, y: (x + y) % 2 == 0, lambda x, y: y % 2 == 0, lambda x, y: x % 3 == 0, lambda x, y: (x + y) % 3 == 0,
         lambda x, y: (x // 3 + y // 2) % 2 == 0, lambda x, y: x * y % 2 + x * y % 3 == 0,
         lambda x, y: (x * y % 2 + x * y % 3) % 2 == 0, lambda x, y: ((x + y) % 2 + x * y % 3) % 2 == 0]
LOG, EXP = [0] * 256, [0] * 512
value = 1
for i in range(255):
    EXP[i] = EXP[i + 255] = value; LOG[value] = i; value <<= 1
    if value & 256: value ^= 0x11D


def find(image, box):
    """按深色部分的外框定位，再在每格中心取样"""
    part = image.crop([round(v) for v in (box[0], box[1], box[0] + box[2], box[1] + box[3])]).convert('L')
    dark = part.point(lambda v: 255 if v < 110 else 0)
    # 四周留的白边不算
    left, top, right, bottom = dark.getbbox()
    side = right - left
    assert abs(side - (bottom - top)) <= 1, ('不是正方形', side, bottom - top)
    # 左上角定位图案的第一行是 7 格黑
    run = 0
    while dark.getpixel((left + run, top + 1)): run += 1
    guess, why = side / (run / 7), None
    for size in sorted(range(21, 78, 4), key=lambda n: abs(n - guess))[:3]:
        try: return read(sample(dark, left, top, side / size, size))
        except AssertionError as e: why = e
    raise why


def sample(dark, left, top, cell, size):
    return [[dark.getpixel((int(left + (x + .5) * cell), int(top + (y + .5) * cell))) > 0 for x in range(size)] for y in range(size)]


def read(g):
    size = len(g); version = (size - 17) // 4
    fmt = 0
    for i, (x, y) in enumerate([(8, 0), (8, 1), (8, 2), (8, 3), (8, 4), (8, 5), (8, 7), (8, 8), (7, 8), (5, 8), (4, 8), (3, 8), (2, 8), (1, 8), (0, 8)]): fmt |= g[y][x] << i
    fmt ^= 0x5412
    rest = fmt >> 10
    for _ in range(10): rest = (rest << 1) ^ ((rest >> 9) * 0x537)
    assert rest == fmt & 0x3FF, '格式信息校验不对'
    assert fmt >> 13 == 0, '纠错等级不是 M'
    mask = MASKS[fmt >> 10 & 7]
    spots = []
    if version > 1:
        count = version // 7 + 2; step = (version * 8 + count * 3 + 5) // (count * 4 - 4) * 2
        spots = [6] + [size - 7 - step * i for i in range(count - 1)][::-1]
    def fixed(x, y):
        if x == 6 or y == 6 or (x < 9 and y < 9) or (x > size - 9 and y < 9) or (x < 9 and y > size - 9): return True
        if version >= 7 and ((x > size - 12 and y < 6) or (y > size - 12 and x < 6)): return True
        for a in spots:
            for b in spots:
                if (a, b) in ((6, 6), (6, size - 7), (size - 7, 6)): continue
                if abs(x - a) <= 2 and abs(y - b) <= 2: return True
        return False
    bits, up, x = [], True, size - 1
    while x > 0:
        if x == 6: x -= 1
        for y in (range(size - 1, -1, -1) if up else range(size)):
            for c in (x, x - 1):
                if not fixed(c, y): bits.append(g[y][c] ^ mask(c, y))
        up = not up; x -= 2
    words = [sum(b << 7 - i for i, b in enumerate(bits[k:k + 8])) for k in range(0, len(bits) // 8 * 8, 8)]
    blocks, ecc = BLOCKS[version], ECC[version]
    short, long_ = len(words) // blocks - ecc, len(words) % blocks
    body = [[] for _ in range(blocks)]; at = 0
    for i in range(short + 1):
        for b in range(blocks):
            if i < short or b >= blocks - long_: body[b].append(words[at]); at += 1
    full = [list(b) for b in body]
    for _ in range(ecc):
        for b in range(blocks): full[b].append(words[at]); at += 1
    for block in full:
        for power in range(ecc):
            total = 0
            for w in block: total = (EXP[LOG[total] + power] if total else 0) ^ w
            assert total == 0, '纠错码不对'
    stream = ''.join(f'{w:08b}' for b in body for w in b)
    assert stream[:4] == '0100', '不是字节模式'
    wide = 8 if version < 10 else 16
    length = int(stream[4:4 + wide], 2)
    return bytes(int(stream[4 + wide + 8 * i:12 + wide + 8 * i], 2) for i in range(length)).decode()


def scan(file, box):
    # 白底的圆角外面是深色，往里收一点再找
    x, y, w, h = box; edge = w * .04
    return find(Image.open(file), (x + edge, y + edge, w - 2 * edge, h - 2 * edge))
