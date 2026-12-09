"""Asks Google's Lyria for a piece of music. Usage: lyria.py OUT_STEM MODEL "prompt". The key comes from GOOGLE_AI_API_KEY."""
import base64, json, os, sys, urllib.request

stem, model, prompt = sys.argv[1], sys.argv[2], sys.argv[3]
body = json.dumps({"contents": [{"parts": [{"text": prompt}]}], "generationConfig": {"responseModalities": ["AUDIO", "TEXT"]}}).encode()
req = urllib.request.Request(f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent", body,
    {"x-goog-api-key": os.environ["GOOGLE_AI_API_KEY"], "Content-Type": "application/json"})
try:
    data = json.load(urllib.request.urlopen(req, timeout=600))
except urllib.error.HTTPError as e:
    print("HTTP", e.code, e.read().decode()[:600]); sys.exit(1)
n = 0
for cand in data.get("candidates", []):
    for part in cand.get("content", {}).get("parts", []):
        if "inlineData" in part:
            mime = part["inlineData"]["mimeType"]
            ext = {"audio/mpeg": "mp3", "audio/mp3": "mp3", "audio/wav": "wav", "audio/ogg": "ogg", "audio/x-wav": "wav"}.get(mime.split(";")[0], "bin")
            raw = base64.b64decode(part["inlineData"]["data"])
            path = f"{stem}{'' if n == 0 else '-' + str(n)}.{ext}"
            open(path, "wb").write(raw); n += 1
            print("saved", path, mime, len(raw))
        elif "text" in part:
            print("text:", part["text"][:300])
if n == 0:
    print("no audio:", json.dumps(data)[:800])
print("usage", data.get("usageMetadata"))
