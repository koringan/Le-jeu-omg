"""Couleurs des statues : bronze patiné et pierre, peints d'après l'ombre (AO), les arêtes et la position."""
import numpy as np
from scipy import ndimage
import sdf


def mel(a, b, t):
    t = np.clip(t, 0, 1)[..., None]
    return a * (1 - t) + b * t


def pas(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def c(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], np.float32) / 255


def creux(normale):
    """Relief fin tiré de la carte de normales : > 0 sur les arêtes, < 0 dans les creux."""
    n = normale[..., :2] * 2 - 1
    d = -(np.gradient(n[..., 0], axis=1) - np.gradient(n[..., 1], axis=0))
    g = ndimage.gaussian_filter(d, 1.2) + 1.5 * ndimage.gaussian_filter(d, 4)
    return -g / (np.percentile(np.abs(g), 97) + 1e-6)


def bronze(ao, arete, pos, haut):
    """Bronze antique : fond brun-noir, arêtes frottées dorées, vert-de-gris dans les creux et les coulures.
    `haut` = normale vers le haut [-1, 1]. Renvoie couleur, métal, rugosité."""
    n1 = sdf.fbm(pos, 0.35, 4, 1)
    n2 = sdf.fbm(pos, 0.09, 3, 9)
    coul = sdf.fbm(pos * np.array([1, 1, 0.12], np.float32), 0.10, 3, 21)
    k = mel(c("94693a"), c("b98a4c"), 0.5 + 0.6 * n1)
    k = mel(k, c("4a3420"), pas(0.70, 0.22, ao) * 0.8)
    vert = pas(0.12, 0.62, (1 - ao) * 0.9 + 0.42 * n2 + 0.40 * coul + 0.10 * haut - 0.22 * arete)
    k = mel(k, mel(c("5c8a76"), c("93b79d"), 0.5 + 0.7 * n2), vert * 0.72)
    or_ = pas(0.25, 1.1, arete + 0.25 * n1) * pas(0.35, 0.8, ao)
    k = mel(k, c("ecc07a"), or_ * 0.85)
    metal = np.clip(0.92 - 0.75 * vert, 0, 1)
    rugo = np.clip(0.40 + 0.38 * vert - 0.12 * or_ + 0.06 * n2, 0.2, 1)
    return k, metal, rugo


def pierre(ao, arete, pos, haut, claire="b9ad97", sombre="6d6353", lichen=0.35):
    n1 = sdf.fbm(pos, 0.5, 5, 3)
    n2 = sdf.fbm(pos, 0.06, 3, 13)
    k = mel(c(sombre), c(claire), 0.55 + 0.45 * n1 + 0.25 * n2 + 0.25 * arete)
    k = k * (0.35 + 0.65 * ao[..., None])
    li = pas(0.25, 0.7, sdf.fbm(pos, 0.22, 4, 33) + 0.35 * haut - 0.15) * lichen
    k = mel(k, c("8a8a5c"), li)
    return k, np.zeros_like(ao), np.clip(0.86 + 0.08 * n2, 0, 1)


def basalte(ao, arete, pos, haut):
    """Pierre volcanique polie par les mains : presque noire, arêtes grises, poussière claire sur le dessus."""
    n1 = sdf.fbm(pos, 0.45, 5, 5)
    n2 = sdf.fbm(pos, 0.035, 2, 17)
    k = mel(c("3d383a"), c("655c5a"), 0.5 + 0.6 * n1 + 0.35 * n2)
    k = k * (0.45 + 0.55 * ao[..., None])
    k = mel(k, c("a89c90"), pas(0.2, 1.2, arete) * 0.65 * pas(0.3, 0.8, ao))
    k = mel(k, c("a8977c"), pas(0.35, 1.0, haut + 0.5 * n1) * 0.28)
    return k, np.zeros_like(ao), np.clip(0.52 + 0.16 * n1 + 0.2 * pas(0.4, 1, haut), 0.3, 1)
