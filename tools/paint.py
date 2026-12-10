"""Paints a new picture with Gemini. Usage: paint.py out.png ASPECT SIZE "prompt" [reference.png ...]   (SIZE is 1K, 2K or 4K)"""
import sys, io, os
from dotenv import load_dotenv
from google import genai
from google.genai import types
from PIL import Image

load_dotenv(os.path.expanduser("~/.claude/skills/gemini-image-gen/scripts/.env")); load_dotenv()
out, aspect, size, prompt = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
parts = []
for ref in sys.argv[5:]:
    im = Image.open(ref).convert("RGBA")
    flat = Image.new("RGBA", im.size, (255, 0, 255, 255)); flat.alpha_composite(im)
    if max(flat.size) > 2048:
        flat.thumbnail((2048, 2048))
    buf = io.BytesIO(); flat.convert("RGB").save(buf, "PNG")
    parts.append(types.Part.from_bytes(data=buf.getvalue(), mime_type="image/png"))
parts.append(prompt)
client = genai.Client(api_key=os.environ.get("GOOGLE_AI_API_KEY") or os.environ.get("GEMINI_API_KEY"))
resp = client.models.generate_content(
    model="gemini-3-pro-image", contents=parts,
    config=types.GenerateContentConfig(response_modalities=["IMAGE", "TEXT"],
                                       image_config=types.ImageConfig(aspect_ratio=aspect, image_size=size)))
for part in resp.candidates[0].content.parts:
    if part.inline_data and part.inline_data.data:
        open(out, "wb").write(part.inline_data.data)
        print(out, Image.open(out).size)
        break
    elif getattr(part, "text", None):
        print(part.text)
