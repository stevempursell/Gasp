from PIL import Image
im = Image.open("hud-concept-v2.png").convert("RGB")
crops = [(0,0,900,130),(1100,20,1650,160),(2380,20,2752,300),(20,290,160,1160),(30,1240,500,1536),(2200,1390,2752,1510),(1230,700,1500,790)]
out = Image.new("RGB", (1600, 1000), (90, 90, 96))
x = y = 20; rowh = 0
for c in crops:
    p = im.crop(c)
    if x + p.width > 1580: x = 20; y += rowh + 20; rowh = 0
    out.paste(p, (x, y)); x += p.width + 20; rowh = max(rowh, p.height)
out.save("hud-crops.png")
