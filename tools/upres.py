"""Asks Gemini to redraw a painting at 2K with the same layout, on magenta. Usage: upres.py in.png out.png "extra words" """
import sys, io, os
from dotenv import load_dotenv
from google import genai
from google.genai import types
from PIL import Image

load_dotenv(os.path.expanduser("~/.claude/skills/gemini-image-gen/scripts/.env")); load_dotenv()
src, out = sys.argv[1], sys.argv[2]
extra = sys.argv[3] if len(sys.argv) > 3 else ""
im = Image.open(src).convert("RGBA")
flat = Image.new("RGBA", im.size, (255, 0, 255, 255)); flat.alpha_composite(im)
buf = io.BytesIO(); flat.convert("RGB").save(buf, "PNG")
w, h = im.size
ratios = {"1:1": 1.0, "4:3": 4 / 3, "5:4": 1.25, "3:4": 0.75, "16:9": 16 / 9}
aspect = min(ratios, key=lambda k: abs(ratios[k] - w / h))
prompt = ("Redraw this exact pixel-art airship at twice the resolution. Keep every object, its position, proportions, "
          "colours and the silhouette EXACTLY where they are, pixel for pixel in layout; change nothing and add nothing. "
          "Only make it sharper: crisp, clean, hard-edged pixel art with finer detail in the wood grain, rivets, rope and "
          "canvas, the same dark outline, no blur, no soft edges, no anti-aliasing haze. Keep the plain solid magenta "
          "#FF00FF background. " + extra)
if extra.startswith("PROMPT:"):
    prompt = extra[7:]
client = genai.Client(api_key=os.environ.get("GOOGLE_AI_API_KEY") or os.environ.get("GEMINI_API_KEY"))
resp = client.models.generate_content(
    model="gemini-3-pro-image",
    contents=[types.Part.from_bytes(data=buf.getvalue(), mime_type="image/png"), prompt],
    config=types.GenerateContentConfig(response_modalities=["IMAGE", "TEXT"],
                                       image_config=types.ImageConfig(aspect_ratio=aspect, image_size="2K")))
for part in resp.candidates[0].content.parts:
    if part.inline_data and part.inline_data.data:
        open(out, "wb").write(part.inline_data.data)
        print(out, Image.open(out).size, "aspect", aspect)
        break
    elif getattr(part, "text", None):
        print(part.text)
