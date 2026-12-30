"""窗口四个圆角外面必须真的透明。用法：python tests/corners.py [exe]
在测试窗口后面垫一块自己开的绿窗口，只看四个角上的那几个像素：该是绿的。
发黑：有的电脑上系统不认透明，把垫在底下的底图当成黑的。发蓝：系统在底图上画了旧式标题栏。所以还要在关掉这个窗口的透明效果、让系统重画标题栏之后再看"""
import ctypes, json, os, subprocess, sys, time, tkinter
from ctypes import wintypes as w
u, g, dwm = ctypes.windll.user32, ctypes.windll.gdi32, ctypes.windll.dwmapi
u.SetProcessDpiAwarenessContext(ctypes.c_void_p(-4))
from fake import env, exe, work
if sys.getwindowsversion().build < 22000: print('Windows 10 是直角，不用测'); sys.exit()
for f, r, a in ((u.GetDC, w.HDC, [w.HWND]), (u.SendMessageW, ctypes.c_ssize_t, [w.HWND, w.UINT, w.WPARAM, w.LPARAM]), (g.GetPixel, w.DWORD, [w.HDC, ctypes.c_int, ctypes.c_int]), (u.ReleaseDC, ctypes.c_int, [w.HWND, w.HDC]), (u.GetWindowRect, w.BOOL, [w.HWND, ctypes.POINTER(w.RECT)]), (u.SetWindowPos, w.BOOL, [w.HWND, w.HWND] + [ctypes.c_int] * 4 + [w.UINT]), (u.GetParent, w.HWND, [w.HWND])): f.restype, f.argtypes = r, a
class Blur(ctypes.Structure): _fields_ = [('flags', w.DWORD), ('on', w.BOOL), ('region', w.HANDLE), ('max', w.BOOL)]
(work / 'corners.json').write_text(json.dumps([{'size': [800, 600], 'wait': 9000}]), 'utf-8')
run = subprocess.Popen([str(exe), '--probe', str(work / 'corners.json')], env={**env, 'BILI_LOUD': '1'}, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
found = []
@ctypes.WINFUNCTYPE(w.BOOL, w.HWND, w.LPARAM)
def each(h, _):
    pid = w.DWORD(); u.GetWindowThreadProcessId(h, ctypes.byref(pid)); t = ctypes.create_unicode_buffer(50); u.GetWindowTextW(h, t, 50)
    if pid.value == run.pid and t.value.startswith('Bili-Space'): found.append(h)
    return True
back = tkinter.Tk(); back.overrideredirect(True); back.configure(bg='#00c000')
def spots():
    for _ in range(6): back.update(); time.sleep(.05)
    r = w.RECT(); u.GetWindowRect(h, ctypes.byref(r)); dc = u.GetDC(None); out = {}
    for name, x, y, i, j in (('左上', r.left, r.top, 1, 1), ('右上', r.right - 1, r.top, -1, 1), ('左下', r.left, r.bottom - 1, 1, -1), ('右下', r.right - 1, r.bottom - 1, -1, -1)):
        # 系统自己的小圆角里面、我们的大圆角外面，就这几个像素
        for k in (6, 7):
            c = g.GetPixel(dc, x + i * k, y + j * k); red, green, blue = c & 255, c >> 8 & 255, c >> 16 & 255
            if green < 70 or red > 40 or blue > 40: out[name, k] = (red, green, blue)
    u.ReleaseDC(None, dc); return out
try:
    time.sleep(3); u.EnumWindows(each, 0); assert found, '没找到窗口'; h = found[0]; TOP = w.HWND(-1); flags = 0x10 | 0x40
    u.SetWindowPos(h, TOP, 60, 60, 0, 0, 0x1 | flags); r = w.RECT(); u.GetWindowRect(h, ctypes.byref(r))
    back.geometry(f'{r.right - r.left + 80}x{r.bottom - r.top + 80}+{r.left - 40}+{r.top - 40}'); back.update(); u.SetWindowPos(u.GetParent(back.winfo_id()) or back.winfo_id(), h, 0, 0, 0, 0, 0x3 | flags)
    bad = {}
    if spots(): bad['刚打开'] = spots()
    for name, message, a in (('激活', 0x86, 1), ('失去激活', 0x86, 0), ('重画边框', 0x85, 1), ('画标题', 0xAE, 0)): u.SendMessageW(h, message, a, 0)
    u.SetWindowTextW(h, 'Bili-Space [test]')
    if spots(): bad['系统重画过标题栏'] = spots()
    off = Blur(1, 0, None, 0); done = dwm.DwmEnableBlurBehindWindow(w.HWND(h), ctypes.byref(off))
    if spots(): bad['系统不认透明', hex(done & 0xffffffff)] = spots()
    assert not bad, bad
finally: run.kill(); back.destroy()
print('窗口圆角外面透明通过')
