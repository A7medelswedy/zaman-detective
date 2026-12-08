"""Pitch-shift a Piper sample up (female/elder variants), keep duration."""
import sys, soundfile as sf, torch, torchaudio.functional as AF
src, dst, steps = sys.argv[1], sys.argv[2], float(sys.argv[3])
a, sr = sf.read(src, dtype="float32")
y = AF.pitch_shift(torch.from_numpy(a).unsqueeze(0), sr, n_steps=steps).squeeze(0).numpy()
sf.write(dst, y, sr)
