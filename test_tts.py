import urllib.request
import json
import os
import base64

key = ''
for line in open('backend/.env').read().splitlines():
    if line.startswith('GEMINI_API_KEY='):
        key = line.split('=', 1)[1].strip().strip('"')
        break

models = ['gemini-2.5-pro-preview-tts', 'gemini-3.1-flash-tts-preview', 'gemini-3.8-flash-tts', 'gemini-3.8-flash-lite-tts']

for model in models:
    url = f'https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent'
    body = {
        'contents': [{'parts': [{'text': 'Say in clear Egyptian Arabic, warm and measured, like a storyteller: أهلاً يا محقق'}]}],
        'generationConfig': {
            'responseModalities': ['AUDIO'],
            'speechConfig': {'voiceConfig': {'prebuiltVoiceConfig': {'voiceName': 'Kore'}}},
        },
    }
    req = urllib.request.Request(url, json.dumps(body).encode(), {'Content-Type': 'application/json', 'x-goog-api-key': key})
    try:
        with urllib.request.urlopen(req, timeout=90) as r:
            data = json.load(r)
            print(f'Model {model} SUCCESS!')
            if 'candidates' in data:
                b64 = data['candidates'][0]['content']['parts'][0]['inlineData']['data']
                audio = base64.b64decode(b64)
                print(f'  Audio length: {len(audio)}')
    except urllib.error.HTTPError as e:
        print(f'Model {model} FAILED: {e.code} {e.reason}')