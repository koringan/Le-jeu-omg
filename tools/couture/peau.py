"""Peau de Sisyphe : retire le short noir du kit (pagne de lin), ajoute hâle, grain et marques.
usage : python peau.py <assets/characters/ubc>   (repart de la version de git, à lancer une seule fois)"""
import sys
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, binary_dilation

p = sys.argv[1] + "/T_Sisyphus_Skin.png"
im = np.asarray(Image.open(p).convert("RGB")).astype(np.float32) / 255
h, w = im.shape[:2]
rng = np.random.default_rng(7)
noise = lambda s: (lambda n: n / (n.std() + 1e-9))(gaussian_filter(rng.standard_normal((h, w)), s, mode="wrap"))
# Short du kit : gris sombre et neutre.
shorts = (im.max(2) < 0.33) & (im.max(2) - im.min(2) < 0.04)
shorts = binary_dilation(gaussian_filter(shorts.astype(np.float32), 3) > 0.5, iterations=5)
eye_guard = np.zeros((h, w), bool); eye_guard[int(.12 * h):int(.25 * h), int(.05 * w):int(.32 * w)] = True
shorts &= ~eye_guard
base = im.copy()
# Contraste des muscles un peu creusé, taches de soleil, grain.
blur = gaussian_filter(im, (14, 14, 0))
im = np.clip(im + (im - blur) * 0.35, 0, 1)
mott = 0.035 * noise(22) + 0.012 * noise(7) + 0.02 * noise(1.6)
im *= (1 + mott)[..., None]
red = np.clip(noise(30), 0, 2)[..., None] * np.array([0.02, -0.006, -0.012])
im += red
spots = np.clip(noise(2.2) - 2.6, 0, 1)[..., None]
im *= 1 - spots * np.array([0.18, 0.28, 0.34])
im *= np.array([0.95, 0.9, 0.86])
im[eye_guard] = base[eye_guard] * 0.4 + im[eye_guard] * 0.6
linen = np.array([0.46, 0.38, 0.28]) * (1 + 0.05 * noise(2) + 0.06 * noise(9))[..., None]
m = gaussian_filter(shorts.astype(np.float32), 1.2)[..., None]
im = im * (1 - m) + linen * m
Image.fromarray((np.clip(im, 0, 1) * 255).astype(np.uint8)).save(p)
