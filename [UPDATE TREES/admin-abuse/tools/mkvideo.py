# frames -> mp4, each frame held until the next one's film time, so the preview runs at the real speed
import os, subprocess, sys
run = sys.argv[1]; out = sys.argv[2]
FF = r"C:\Users\physt\AppData\Local\Programs\Python\Python310\ffmpeg.exe"
files = sorted(f for f in os.listdir(run) if f.startswith("f") and f.endswith(".jpg"))
ms = [int(f[1:7]) - 5000 for f in files]
# from the bars closing to the game back
keep = [i for i, m in enumerate(ms) if -1800 <= m <= 52800]
lst = os.path.join(run, "list.txt")
with open(lst, "w") as fh:
    for a, b in zip(keep, keep[1:]):
        fh.write("file '%s'\nduration %.4f\n" % (os.path.abspath(os.path.join(run, files[a])).replace("\\", "/"), (ms[b] - ms[a]) / 1000))
    fh.write("file '%s'\n" % os.path.abspath(os.path.join(run, files[keep[-1]])).replace("\\", "/"))
subprocess.run([FF, "-y", "-loglevel", "error", "-f", "concat", "-safe", "0", "-i", lst, "-vf", "scale=1280:720,fps=30", "-c:v", "libx264", "-crf", "24", "-preset", "medium", "-pix_fmt", "yuv420p", "-movflags", "+faststart", out], check=True)
print(os.path.getsize(out) // 1024, "KB", len(keep), "frames")
