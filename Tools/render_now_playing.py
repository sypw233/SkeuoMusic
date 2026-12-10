"""按 App 真实常量（SkeuoLayoutTokens / NowPlayingLayout）渲染一张正在播放页示意图。
这是几何渲染，不是真机截图；用途是核对区域尺寸与相对位置是否和 2011 年 iOS 5 一致。
用法：先编译 verify/frameprint 输出 JSON，再 python3 verify/render_now_playing.py
"""
from PIL import Image, ImageDraw, ImageFont
import json, subprocess

import sys
MODE = sys.argv[1] if len(sys.argv) > 1 else "now-playing"
frames = json.loads(subprocess.check_output(["verify/frameprint/fm"]).decode().strip())
S = 3
W, H = 402 * S, 874 * S
img = Image.new("RGB", (W, H), (0, 0, 0))
d = ImageDraw.Draw(img)

CJK = "/usr/share/fonts/truetype/droid/DroidSansFallbackFull.ttf"
LAT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
def latin(pt): return ImageFont.truetype(LAT, int(pt * S))
def cjk(pt): return ImageFont.truetype(CJK, int(pt * S))

def L(a, b, t): return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))

def gradient(y0, y1, stops, x0=0, x1=402):
    total = max(1, int((y1 - y0) * S))
    for i in range(total):
        t = i / total
        c = stops[-1][1]
        for k in range(len(stops) - 1):
            if stops[k][0] <= t <= stops[k + 1][0]:
                span = max(1e-6, stops[k + 1][0] - stops[k][0])
                c = L(stops[k][1], stops[k + 1][1], (t - stops[k][0]) / span)
                break
        yy = int(y0 * S) + i
        d.line([(int(x0 * S), yy), (int(x1 * S), yy)], fill=c)

nav = frames["navContent"]
# ---- 状态栏（全面屏 iPhone 上由系统绘制，这里按系统样式示意）----
d.text((26 * S, nav[1] / 2 * S), "9:41", font=latin(16), fill=(255, 255, 255), anchor="lm")
# 右侧：信号 / Wi-Fi / 电量（画出来，避免字体缺字）
sy = nav[1] / 2
for i in range(4):
    hbar = 3 + i * 2
    d.rectangle([((W / S - 92 + i * 5) * S), (sy + 4 - hbar) * S, ((W / S - 90 + i * 5) * S), (sy + 4) * S], fill=(255, 255, 255))
d.arc([((W / S - 66) * S), (sy - 6) * S, ((W / S - 50) * S), (sy + 6) * S], 200, 340, fill=(255, 255, 255), width=2 * S)
d.arc([((W / S - 62) * S), (sy - 2) * S, ((W / S - 54) * S), (sy + 4) * S], 200, 340, fill=(255, 255, 255), width=2 * S)
d.rounded_rectangle([((W / S - 40) * S), (sy - 6) * S, ((W / S - 22) * S), (sy + 6) * S], radius=2 * S, outline=(255, 255, 255), width=1)
d.rectangle([((W / S - 38) * S), (sy - 4) * S, ((W / S - 28) * S), (sy + 4) * S], fill=(255, 255, 255))

# ---- 导航栏：亮面渐变（色带取自官方手册截图采样）----
gradient(nav[1], nav[1] + nav[3], [(0.0, (39, 36, 37)), (0.10, (64, 64, 64)), (0.31, (73, 73, 73)),
                                   (0.60, (88, 88, 88)), (0.83, (123, 123, 123)), (0.93, (37, 37, 37)), (1.0, (0, 0, 0))])
d.line([(0, int(nav[1] * S)), (W, int(nav[1] * S))], fill=(150, 150, 150))

cy = nav[1] + nav[3] / 2
d.text((W / 2, (cy - 13) * S), "The Beatles", font=latin(10), fill=(198, 198, 198), anchor="mm")
d.text((W / 2, cy * S), "Come Together", font=latin(13), fill=(255, 255, 255), anchor="mm")
d.text((W / 2, (cy + 13) * S), "Abbey Road", font=latin(10), fill=(178, 178, 178), anchor="mm")

def button(x, y, w, h):
    d.rounded_rectangle([int(x * S), int(y * S), int((x + w) * S), int((y + h) * S)],
                        radius=int(6 * S), fill=(58, 58, 58), outline=(120, 120, 120), width=1)

# 返回按钮
bx, by, bw, bh = 8, cy - 15, 46, 30
button(bx, by, bw, bh)
d.line([((bx + 14) * S, (cy - 7) * S), ((bx + 7) * S, cy * S), ((bx + 14) * S, (cy + 7) * S)],
       fill=(255, 255, 255), width=3 * S)
# 曲目列表按钮
lx, ly, lw, lh = 402 - 8 - 34, cy - 15, 34, 30
button(lx, ly, lw, lh)
for k in range(3):
    yy = cy - 7 + k * 7
    d.line([((lx + 9) * S, yy * S), ((lx + 25) * S, yy * S)], fill=(235, 235, 235), width=2 * S)

# ---- 封面：铺满封面区，按长宽比裁切（aspect fill）----
a = frames["artwork"]
art = Image.open("SkeuoMusic/Resources/DemoArtwork/demo-glass-garden.png").convert("RGB")
tw, th = int(a[2] * S), int(a[3] * S)
sw, sh = art.size
scale = max(tw / sw, th / sh)
art = art.resize((max(1, int(sw * scale)), max(1, int(sh * scale))), Image.LANCZOS)
left = (art.size[0] - tw) // 2
top = (art.size[1] - th) // 2
img.paste(art.crop((left, top, left + tw, top + th)), (int(a[0] * S), int(a[1] * S)))

# ---- 控制带 ----
cb = frames["controlBand"]
gradient(cb[1], cb[1] + cb[3], [(0.0, (0, 0, 0)), (0.04, (118, 118, 118)), (0.14, (78, 78, 78)),
                                (0.55, (46, 47, 47)), (0.85, (26, 26, 27)), (1.0, (0, 0, 0))])
bcy = cb[1] + cb[3] / 2

def tri(x, y, h, direction, w=13):
    d.polygon([(x * S, (y - h) * S), (x * S, (y + h) * S), ((x + direction * w) * S, y * S)], fill=(242, 242, 242))

# 上一首（26 点高）
tri(50, bcy, 13, -1); tri(60, bcy, 13, -1)
# 暂停（30 点高）
d.rectangle([(192 * S), (bcy - 15) * S, (197.5 * S), (bcy + 15) * S], fill=(255, 255, 255))
d.rectangle([(204.5 * S), (bcy - 15) * S, (210 * S), (bcy + 15) * S], fill=(255, 255, 255))
# 下一首（26 点高）
tri(330, bcy, 13, 1); tri(340, bcy, 13, 1)
# AirPlay（30 点高）
d.polygon([(362 * S, (bcy - 13) * S), (388 * S, (bcy - 13) * S), (375 * S, (bcy + 2) * S)],
          outline=(242, 242, 242), width=2 * S)
d.rectangle([(362 * S), (bcy + 4) * S, (388 * S), (bcy + 15) * S], outline=(242, 242, 242), width=2 * S)

# ---- 音量区：白色轨道 + 蓝色已填 + 白色圆钮 ----
vs = frames["volumeSlider"]
va = frames["volumeArea"]
track_h = 9
thumb = 23
ty = vs[1] + vs[3] / 2
knob_x = vs[0] + vs[2] * 0.62
d.rounded_rectangle([int(vs[0] * S), int((ty - track_h / 2) * S), int((vs[0] + vs[2]) * S), int((ty + track_h / 2) * S)],
                    radius=int(track_h / 2 * S), fill=(217, 217, 217), outline=(90, 90, 90))
d.rounded_rectangle([int(vs[0] * S), int((ty - track_h / 2) * S), int(knob_x * S), int((ty + track_h / 2) * S)],
                    radius=int(track_h / 2 * S), fill=(30, 116, 216))
d.ellipse([int((knob_x - thumb / 2) * S), int((ty - thumb / 2) * S),
           int((knob_x + thumb / 2) * S), int((ty + thumb / 2) * S)], fill=(250, 250, 250), outline=(120, 120, 120))

if MODE == "more-controls":
    # 更多控制蒙层：78 点高，压在封面顶部，封面在蒙层后隐约可见
    panel_h = 78
    top = a[1]
    overlay = Image.new("RGBA", (W, int(panel_h * S)), (0, 0, 0, 196))
    img.paste(Image.alpha_composite(img.crop((0, int(top * S), W, int(top * S) + int(panel_h * S))).convert("RGBA"), overlay).convert("RGB"),
              (0, int(top * S)))
    d = ImageDraw.Draw(img)
    d.line([(0, int(top * S)), (W, int(top * S))], fill=(0, 0, 0))
    d.text((W / 2, (top + 13) * S), "2 of 9", font=latin(11), fill=(255, 255, 255), anchor="mm")
    d.text((16 * S, (top + 30) * S), "0:41", font=latin(11), fill=(215, 215, 215), anchor="lm")
    d.text((W - 16 * S, (top + 30) * S), "-2:15", font=latin(11), fill=(215, 215, 215), anchor="rm")
    sy2 = top + 30
    d.rounded_rectangle([int(64 * S), int((sy2 - 1.5) * S), int((W - 64) * S), int((sy2 + 1.5) * S)],
                        radius=int(1.5 * S), fill=(90, 90, 90))
    d.rounded_rectangle([int(64 * S), int((sy2 - 1.5) * S), int((64 + (W - 128) * 0.23) * S), int((sy2 + 1.5) * S)],
                        radius=int(1.5 * S), fill=(215, 215, 215))
    d.ellipse([int((64 + (W - 128) * 0.23 - 5) * S), int((sy2 - 5) * S),
               int((64 + (W - 128) * 0.23 + 5) * S), int((sy2 + 5) * S)], fill=(240, 240, 240))
    iy = top + 58
    for cx, kind in zip([54, 152, 250, 348], ["repeat", "like", "genius", "shuffle"]):
        if kind == "repeat":
            d.arc([int((cx - 9) * S), int((iy - 7) * S), int((cx + 9) * S), int((iy + 7) * S)], 40, 320, fill=(235, 235, 235), width=2 * S)
        elif kind == "like":
            d.polygon([(cx * S, (iy + 7) * S), ((cx - 9) * S, (iy - 2) * S), ((cx - 5) * S, (iy - 8) * S),
                       (cx * S, (iy - 4) * S), ((cx + 5) * S, (iy - 8) * S), ((cx + 9) * S, (iy - 2) * S)], fill=(235, 235, 235))
        elif kind == "genius":
            for k in range(3):
                d.line([(cx * S, (iy - 7 + k * 6) * S), ((cx + 8) * S, (iy - 7 + k * 6) * S)], fill=(235, 235, 235), width=2 * S)
        else:
            d.line([((cx - 9) * S, (iy - 6) * S), (cx * S, (iy + 1) * S), ((cx + 9) * S, (iy - 6) * S)], fill=(235, 235, 235), width=2 * S)
            d.line([((cx - 6) * S, (iy - 2) * S), (cx * S, (iy + 5) * S), ((cx + 6) * S, (iy - 2) * S)], fill=(235, 235, 235), width=2 * S)
    img.save("verify/geometry-render-more-controls.png")
else:
    img.save("verify/geometry-render-now-playing.png")
print("saved", img.size)
