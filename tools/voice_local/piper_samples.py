"""Generate Piper Arabic samples for real game lines (local, offline)."""
import sys, wave, time
from pathlib import Path
from piper import PiperVoice

OUT = Path(sys.argv[1])
VOICE = sys.argv[2]
LINES = [
    ("oba", "أنا ماسبتش خيمتي طول الليل، اسأل أي حد في القبيلة."),
    ("neferet", "ماعت شاهدة عليّا، أنا كنت في المعبد وقت الغروب."),
    ("umm_hamdan", "أهلاً يا ضنايا. أنا أم حمدان، وده بيت جدّي، وقف أصيل."),
    ("archivist", "في الأرشيف، الورق مش بيتحرق. الورق بيتعدّل."),
    ("narrator", "حبر لسه مبلول على وثيقة عمرها ألف سنة."),
]
voice = PiperVoice.load(VOICE)
tag = Path(VOICE).stem
for i, (who, text) in enumerate(LINES, 1):
    t0 = time.time()
    path = OUT / f"piper_{tag}_{i}_{who}.wav"
    with wave.open(str(path), "wb") as wf:
        voice.synthesize_wav(text, wf)
    print(f"{path.name}: {time.time() - t0:.2f}s")
