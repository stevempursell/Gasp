"""Call Gemini image generation (Art G). Usage: gen.py OUT.png ASPECT "prompt" [ref1.png ...]
Reads GOOGLE_AI_API_KEY from the environment; never prints it. Appends one line per image to scripts/gen-log.txt."""
import os, sys, datetime
from pathlib import Path
from google import genai
from google.genai import types
from PIL import Image

out, aspect, prompt, *refs = sys.argv[1:]
client = genai.Client(api_key=os.environ["GOOGLE_AI_API_KEY"])
contents = [prompt] + [Image.open(r) for r in refs]
resp = client.models.generate_content(
    model="gemini-3-pro-image",
    contents=contents,
    config=types.GenerateContentConfig(
        response_modalities=["IMAGE", "TEXT"],
        image_config=types.ImageConfig(aspect_ratio=aspect, image_size="2K"),
    ),
)
saved = False
for part in resp.candidates[0].content.parts:
    if part.inline_data and part.inline_data.data and not saved:
        Path(out).write_bytes(part.inline_data.data); saved = True
    elif getattr(part, "text", None):
        print("model text:", part.text[:300])
log = Path(__file__).with_name("gen-log.txt")
with log.open("a", encoding="utf-8") as f:
    f.write(f"{datetime.datetime.now():%Y-%m-%d %H:%M} {out} saved={saved} refs={refs}\n")
print("saved" if saved else "NO IMAGE", out)
