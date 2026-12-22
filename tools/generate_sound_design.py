"""Synthétise les sons d'ambiance et les instruments de SISYPHUS (OGG Vorbis).

Usage : python3 tools/generate_sound_design.py SISYPHUS_V9_2/assets/audio
Dépendances : numpy, ffmpeg (encodeur libvorbis).

Tout est généré par calcul (graine fixe) : aucun échantillon tiers, donc CC0.
- Ambiances en boucle sans raccord (stéréo) : le bruit est façonné dans le
  domaine fréquentiel (FFT circulaire, donc périodique) et toutes les
  modulations font un nombre entier de cycles sur la boucle.
  amb_breeze (brise chaude), amb_cicadas (cigales de 16 h), amb_crickets
  (grillons du coucher), amb_high_wind (vent froid des cimes).
- Ponctuels : bird_1..4 (oiseaux, panoramique intégré), owl (chouette).
- Instruments (mono) : lyre_d3/a3/d4 (corde pincée Karplus-Strong),
  aulos_drone (bourdon d'anche double en boucle, ré), aulos_note (la),
  drum_dum / drum_tek (tambour sur cadre).
- Événements (mono) : fall_thud (rebond du rocher dans la chute),
  rock_crash (éboulis heurté).
- Voix : revolt_cry (« HA ! » de quelques hommes, Cri de révolte),
  chorus_swell (chœur tenu de la chute parfaite).
- Cinématique de fin (ending_scene.gd) : ending_theme (chœur, puis lyre et aulos,
  stéréo, calé sur les plans 6 à 10), breath (Sisyphe souffle).
  Pour ne régénérer qu'eux : ajouter leurs noms après le dossier de sortie.
"""
import os, subprocess, sys, tempfile, wave
import numpy as np

SR = 44100
rng = np.random.default_rng(1729)


def write_ogg(path, data, quality=3):
    data = np.asarray(data, dtype=np.float64)
    if data.ndim == 1:
        data = data[:, None]
    peak = np.max(np.abs(data))
    if peak > 0:
        data = data / peak * 0.89
    pcm = (data * 32767).astype("<i2")
    with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tmp:
        wav_path = tmp.name
    with wave.open(wav_path, "wb") as w:
        w.setnchannels(pcm.shape[1])
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(pcm.tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav_path,
                    "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)
    os.remove(wav_path)


def shaped_noise(n, shape):
    """Bruit périodique de n échantillons dont le spectre d'amplitude vaut shape(f)."""
    freqs = np.fft.rfftfreq(n, 1.0 / SR)
    spec = (rng.normal(size=freqs.size) + 1j * rng.normal(size=freqs.size)) * shape(freqs)
    spec[0] = 0
    out = np.fft.irfft(spec, n)
    return out / (np.std(out) + 1e-12)


def band(fc, width):
    return lambda f: np.exp(-0.5 * ((f - fc) / width) ** 2)


def lowpass_shape(fc, slope=1.0):
    return lambda f: 1.0 / (1.0 + (f / fc) ** (2 * slope)) / np.sqrt(np.maximum(f, 20.0) / 20.0)


def lfo(n, cycles, phase=0.0):
    t = np.arange(n) / n
    return 0.5 + 0.5 * np.sin(2 * np.pi * (cycles * t) + phase)


def place(buf, event, pos):
    """Ajoute event dans buf à la position pos, en repliant sur la boucle."""
    n = buf.shape[0]
    idx = (np.arange(event.shape[0]) + pos) % n
    np.add.at(buf, idx, event)


def stereo(mono, pan):
    left = np.cos((pan + 1) * np.pi / 4)
    right = np.sin((pan + 1) * np.pi / 4)
    return np.stack([mono * left, mono * right], axis=1)


def fft_filter(x, shape):
    spec = np.fft.rfft(x)
    return np.fft.irfft(spec * shape(np.fft.rfftfreq(x.size, 1.0 / SR)), x.size)


# --- Ambiances --------------------------------------------------------------

def amb_breeze(seconds=24):
    n = SR * seconds
    out = np.zeros((n, 2))
    for ch in range(2):
        low = shaped_noise(n, lowpass_shape(420, 1.2))
        mid = shaped_noise(n, band(900, 380))
        gust = 0.35 + 0.65 * lfo(n, 3, ch * 1.3) * (0.6 + 0.4 * lfo(n, 5, 2.0 + ch))
        out[:, ch] = low * gust + mid * 0.22 * lfo(n, 4, 0.7 + ch) * gust
    # Feuillage : bruissements brefs, aigus, au gré des rafales.
    for _ in range(70):
        length = int(SR * rng.uniform(0.15, 0.5))
        env = np.sin(np.linspace(0, np.pi, length)) ** 2
        rustle = fft_filter(rng.normal(size=length), band(rng.uniform(2500, 5000), 1200)) * env
        place(out, stereo(rustle * rng.uniform(0.05, 0.16), rng.uniform(-0.8, 0.8)), rng.integers(n))
    return out


def amb_cicadas(seconds=24):
    n = SR * seconds
    out = np.zeros((n, 2))
    t = np.arange(n) / SR
    for i in range(7):
        carrier = shaped_noise(n, band(rng.uniform(4200, 6800), rng.uniform(500, 1100)))
        rate = rng.uniform(95, 180)
        # Train d'impulsions des cymbales : crête étroite à « rate » Hz.
        pulses = np.maximum(0.0, np.sin(2 * np.pi * rate * t + rng.uniform(0, 6))) ** 6
        swell_cycles = int(rng.choice([2, 3, 4, 6]))
        swell = lfo(n, swell_cycles, rng.uniform(0, 6)) ** 2.5
        distance = rng.uniform(0.2, 1.0)
        voice = carrier * (0.25 + pulses) * swell * distance
        out += stereo(voice, rng.uniform(-0.9, 0.9))
    out[:, 0] += shaped_noise(n, lowpass_shape(300)) * 0.12
    out[:, 1] += shaped_noise(n, lowpass_shape(300)) * 0.12
    return out


def amb_crickets(seconds=24):
    n = SR * seconds
    out = np.zeros((n, 2))
    for ch in range(2):
        out[:, ch] = shaped_noise(n, lowpass_shape(300, 1.3)) * 0.35 * (0.5 + 0.5 * lfo(n, 2, ch))
    for c in range(6):
        freq = rng.uniform(3900, 4900)
        period = rng.uniform(0.55, 0.95)
        pan = rng.uniform(-0.9, 0.9)
        gain = rng.uniform(0.08, 0.3)
        pos = rng.uniform(0, period)
        while pos < seconds:
            chirp = np.zeros(int(SR * 0.12))
            for k in range(3):
                length = int(SR * 0.022)
                start = int(SR * 0.032 * k)
                tt = np.arange(length) / SR
                chirp[start:start + length] += np.sin(2 * np.pi * freq * tt) * np.sin(np.linspace(0, np.pi, length))
            place(out, stereo(chirp * gain, pan), int(pos * SR))
            pos += period * rng.uniform(0.93, 1.07)
    return out


def amb_high_wind(seconds=24):
    n = SR * seconds
    out = np.zeros((n, 2))
    for ch in range(2):
        body = shaped_noise(n, lowpass_shape(260, 1.5)) * (0.4 + 0.6 * lfo(n, 2, ch * 0.9))
        out[:, ch] = body
        # Sifflements : bandes étroites dont l'intensité se relaie.
        for k, fc in enumerate([520, 760, 1040, 1380]):
            whistle = shaped_noise(n, band(fc * rng.uniform(0.95, 1.05), 22 + 8 * k))
            out[:, ch] += whistle * 0.28 * lfo(n, int(rng.choice([1, 2, 3])), rng.uniform(0, 6)) ** 3
    return out


# --- Ponctuels --------------------------------------------------------------

def bird(variant):
    r = np.random.default_rng(100 + variant)
    notes = r.integers(3, 8)
    parts = []
    base = r.uniform(2600, 4200)
    for _ in range(notes):
        length = r.uniform(0.05, 0.14)
        m = int(SR * length)
        tt = np.arange(m) / SR
        f0 = base * r.uniform(0.85, 1.25)
        f1 = f0 * r.uniform(0.7, 1.4)
        freq = np.linspace(f0, f1, m) + 120 * np.sin(2 * np.pi * r.uniform(25, 60) * tt)
        phase = 2 * np.pi * np.cumsum(freq) / SR
        env = np.sin(np.linspace(0, np.pi, m)) ** 1.5
        parts.append((np.sin(phase) + 0.18 * np.sin(2 * phase)) * env)
        parts.append(np.zeros(int(SR * r.uniform(0.03, 0.12))))
    mono = np.concatenate(parts + [np.zeros(int(SR * 0.2))])
    return stereo(mono, r.uniform(-0.85, 0.85))


def owl():
    parts = [np.zeros(int(SR * 0.05))]
    for length, f0, f1, gap in ((0.42, 400, 380, 0.32), (0.75, 395, 350, 0.1)):
        m = int(SR * length)
        freq = np.linspace(f0, f1, m)
        phase = 2 * np.pi * np.cumsum(freq) / SR
        env = np.minimum(1.0, np.linspace(0, 6, m)) * np.linspace(1, 0, m) ** 0.7
        breath = fft_filter(rng.normal(size=m), band(f0 * 2, 300)) * 0.12
        parts.append((np.sin(phase) + 0.1 * np.sin(2 * phase) + breath) * env)
        parts.append(np.zeros(int(SR * gap)))
    mono = np.concatenate(parts + [np.zeros(int(SR * 0.4))])
    return stereo(mono, 0.55)


# --- Instruments ------------------------------------------------------------

def lyre(freq, seconds=3.2):
    n = int(SR * seconds)
    period = SR / freq
    p = int(period)
    frac = period - p
    buf = rng.uniform(-1, 1, p)
    # Pincement : excitation filtrée (plus douce qu'un bruit blanc pur).
    buf = np.convolve(buf, np.ones(3) / 3, mode="same")
    out = np.zeros(n)
    out[:p] = buf
    decay = 0.9965
    for i in range(p, n):
        a = out[i - p]
        b = out[i - p - 1] if i - p - 1 >= 0 else 0.0
        out[i] = decay * ((1 - frac) * (0.5 * a + 0.5 * b) + frac * b)
    t = np.arange(n) / SR
    # Caisse de résonance : deux modes graves amortis, excités par l'attaque.
    body = np.zeros(n)
    for f, d in ((210, 7.0), (430, 11.0)):
        body += np.sin(2 * np.pi * f * t) * np.exp(-d * t) * 0.12
    env = np.minimum(1.0, t / 0.003) * np.exp(-t * 0.6)
    return (out + body) * env


def aulos_wave(freq, n, vib_rate, vib_depth):
    t = np.arange(n) / SR
    # Phase intégrée : vibrato périodique si vib_rate × durée est entier.
    phase = 2 * np.pi * freq * t + (vib_depth * freq / vib_rate) * np.sin(2 * np.pi * vib_rate * t)
    wave_sum = np.zeros(n)
    for h in range(1, 14):
        formant = np.exp(-0.5 * ((h * freq - 1150) / 650) ** 2) + 0.45 / h
        odd = 1.0 if h % 2 else 0.62
        wave_sum += np.sin(h * phase) * formant * odd / h ** 0.6
    breath = fft_filter(rng.normal(size=n), band(2400, 900)) * 0.06
    return wave_sum / np.max(np.abs(wave_sum)) + breath


def aulos_drone(seconds=8):
    n = SR * seconds
    freq = round(146.83 * seconds) / seconds  # nombre entier de cycles : boucle sans clic
    a = aulos_wave(freq, n, 5.0 / 1.0, 0.004)
    b = aulos_wave(freq * 1.5 * (1 + 0.0) , n, 4.0, 0.003)  # quinte (la) en second tuyau
    swell = 0.82 + 0.18 * lfo(n, 2)
    return (a + 0.45 * b) * swell


def aulos_note(freq=220.0, seconds=1.6):
    n = int(SR * seconds)
    t = np.arange(n) / SR
    env = np.minimum(1.0, t / 0.09) * np.minimum(1.0, (seconds - t) / 0.35)
    return aulos_wave(freq, n, 5.5, 0.007) * np.maximum(env, 0.0)


def drum_dum(seconds=1.0):
    n = int(SR * seconds)
    t = np.arange(n) / SR
    freq = 62 + 60 * np.exp(-t * 18)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    skin = fft_filter(rng.normal(size=n), lowpass_shape(900, 2.0)) * np.exp(-t * 35) * 0.6
    return np.sin(phase) * np.exp(-t * 4.2) + skin


def drum_tek(seconds=0.35):
    n = int(SR * seconds)
    t = np.arange(n) / SR
    rim = fft_filter(rng.normal(size=n), band(2800, 1200)) * np.exp(-t * 40)
    knock = np.sin(2 * np.pi * 380 * t) * np.exp(-t * 30) * 0.7
    return rim * 0.6 + knock


# --- Événements -------------------------------------------------------------

def fall_thud(seconds=1.6):
    """Rocher de 2,6 m qui retombe sur la terre : coup sourd, sol qui tremble, terre projetée."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    freq = 38 + 55 * np.exp(-t * 14)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    body = np.sin(phase) * np.exp(-t * 3.2)
    rumble = fft_filter(rng.normal(size=n), lowpass_shape(160, 2.0)) * np.exp(-t * 2.2) * 0.5
    dirt = fft_filter(rng.normal(size=n), band(1400, 900)) * np.exp(-t * 9) * 0.35
    out = body + rumble + dirt
    for _ in range(14):  # mottes et cailloux qui retombent
        m = int(SR * 0.03)
        grain = fft_filter(rng.normal(size=m), band(rng.uniform(1800, 4200), 700)) * np.exp(-np.arange(m) / (SR * 0.006))
        pos = int(SR * rng.uniform(0.12, 0.9))
        out[pos:pos + m] += grain * rng.uniform(0.05, 0.2)
    return out


def rock_crash(seconds=1.2):
    """Éboulis heurté : choc de pierre contre pierre, craquement, gravier."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    knock = np.zeros(n)
    for f, d in ((310, 26), (590, 34), (1130, 48), (1870, 60)):
        knock += np.sin(2 * np.pi * f * t + rng.uniform(0, 6)) * np.exp(-t * d)
    crack = fft_filter(rng.normal(size=n), band(2600, 1600)) * np.exp(-t * 22)
    thump = np.sin(2 * np.pi * (70 + 40 * np.exp(-t * 20)) * t) * np.exp(-t * 7)
    out = knock * 0.5 + crack * 0.7 + thump * 0.6
    for _ in range(26):
        m = int(SR * 0.02)
        grain = fft_filter(rng.normal(size=m), band(rng.uniform(2500, 6000), 900)) * np.exp(-np.arange(m) / (SR * 0.004))
        pos = int(SR * (0.05 + rng.exponential(0.22)))
        if pos + m < n:
            out[pos:pos + m] += grain * rng.uniform(0.08, 0.3)
    return out


# --- Voix (Cri de révolte) --------------------------------------------------

def vowel_voice(f0, n, formants, jitter=0.004, seed=0):
    """Voix d'homme synthétique : impulsions glottiques filtrées par des formants."""
    r = np.random.default_rng(seed)
    t = np.arange(n) / SR
    freq = f0 * (1 + jitter * np.sin(2 * np.pi * r.uniform(4.5, 6.0) * t) + 0.002 * r.normal(size=n).cumsum() / np.sqrt(n))
    phase = np.cumsum(freq) / SR
    source = (phase % 1.0) - 0.5  # dent de scie riche en harmoniques
    source += fft_filter(r.normal(size=n), band(3000, 1500)) * 0.05  # souffle
    spec_shape = lambda f: sum(a * np.exp(-0.5 * ((f - fc) / bw) ** 2) for fc, bw, a in formants) + 0.02
    return fft_filter(source, spec_shape)


VOWEL_A = ((730, 90, 1.0), (1090, 110, 0.5), (2440, 160, 0.25))
VOWEL_O = ((500, 80, 1.0), (850, 100, 0.45), (2400, 160, 0.12))


def revolt_cry(seconds=0.75):
    """« HA ! » de quelques hommes : attaque sèche, voyelle a, chute de hauteur."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, f0 in enumerate((110, 111.5, 147, 165, 220)):
        v = vowel_voice(f0, n, VOWEL_A, 0.006, seed=40 + k)
        out += v * (1.0 if k < 3 else 0.6)
    env = np.minimum(1.0, t / 0.012) * np.exp(-t * 4.5)
    pitch_drop = 1.0  # la chute de hauteur est faite par pitch_scale dans le jeu
    attack = fft_filter(rng.normal(size=n), band(1800, 1200)) * np.exp(-t * 60) * 0.6  # « H » expiré
    return (out / np.max(np.abs(out)) + attack) * env * pitch_drop


def chorus_swell(seconds=4.0):
    """Chœur tenu (ré-la-ré-fa#) qui gonfle : la chute parfaite."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for k, f0 in enumerate((73.42, 110.0, 146.83, 185.0, 220.0, 293.66)):
        for voice in range(2):
            out += vowel_voice(f0 * (1 + 0.003 * (voice - 0.5)), n, VOWEL_O if k < 2 else VOWEL_A, 0.007, seed=80 + k * 2 + voice)
    env = np.minimum(1.0, t / 0.9) ** 1.5 * np.minimum(1.0, (seconds - t) / 1.4)
    return out * np.maximum(env, 0.0)


# --- Cinématique de fin -----------------------------------------------------

# Instants (s) depuis le début du plan 6 où le rocher frappe la pente : ceux de
# BOUNCES dans ending_scene.gd, moins les 3 s du plan 5.
ENDING_BOUNCES = (0.6, 1.9, 3.0, 4.0, 4.9, 5.7, 6.4, 7.0, 7.5)
ENDING_SECONDS = 47.0


def note(semitones):
    """Hauteur en demi-tons au-dessus de ré2 (73,42 Hz)."""
    return 73.42 * 2 ** (semitones / 12.0)


def choir_chord(notes, seconds, attack, release, seed):
    n = int(SR * seconds)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for k, semis in enumerate(notes):
        for voice in range(3):
            v = vowel_voice(note(semis) * (1 + 0.003 * (voice - 1)), n, VOWEL_O if semis < 12 else VOWEL_A, 0.006, seed=seed + k * 3 + voice)
            out += stereo(v / (np.max(np.abs(v)) + 1e-9), -0.6 + 0.6 * voice)
    env = np.minimum(1.0, t / attack) ** 1.3 * np.clip((seconds - t) / release, 0.0, 1.0)
    return out / len(notes) / 3 * env[:, None]


def ending_theme():
    """La fin : le chœur porte la chute (0-13 s), la lyre le crépuscule (13-21 s), puis l'aube."""
    n = int(SR * ENDING_SECONDS)
    out = np.zeros((n, 2))

    def add(event, at, gain, pan=0.0):
        event = np.asarray(event)
        if event.ndim == 1:
            event = stereo(event / (np.max(np.abs(event)) + 1e-9), pan)
        start = int(at * SR)
        end = min(n, start + event.shape[0])
        out[start:end] += event[:end - start] * gain

    strings = {}

    def pluck(at, semis, gain, pan=0.0):
        if semis not in strings:
            strings[semis] = lyre(note(semis), 3.6)
        add(strings[semis], at, gain, pan)

    def reed(at, semis, seconds, gain):
        add(aulos_note(note(semis), seconds), at, gain, 0.25)

    # Plans 6 et 7 : ré mineur, do, sol, puis ré majeur quand le rocher est à lui.
    add(choir_chord((0, 7, 12), 4.0, 1.4, 1.0, 200), 0.0, 0.55)
    add(choir_chord((0, 7, 12, 15), 3.0, 0.7, 0.9, 230), 3.0, 0.8)
    add(choir_chord((-2, 10, 14, 17), 2.0, 0.4, 0.7, 260), 5.4, 0.95)
    add(choir_chord((5, 12, 17, 21), 2.0, 0.4, 0.7, 290), 6.8, 1.1)
    add(choir_chord((0, 7, 12, 16, 19, 24), 5.4, 0.5, 2.8, 320), 8.1, 1.45)
    for k, at in enumerate(ENDING_BOUNCES):
        add(drum_dum(1.4), at, 0.34 + 0.05 * k)
    add(drum_dum(2.0), 8.1, 0.9)

    # Plan 8 : la lyre seule, en dorien, au pas de Sisyphe.
    for at, semis in ((13.6, 12), (14.5, 19), (15.2, 17), (15.9, 15), (17.0, 14), (17.7, 12), (18.4, 10), (19.3, 7), (20.2, 9)):
        pluck(at, semis, 0.42, -0.2)
    add(choir_chord((0, 7), 8.0, 2.5, 2.5, 380), 13.2, 0.28)

    # Plans 9 et 10 : l'aube, ré majeur ; la lyre monte, l'aulos dit le thème.
    bars = ((21.2, (0, 7, 12, 16)), (24.4, (5, 12, 17, 21)), (27.6, (-3, 9, 12, 16)), (30.8, (7, 14, 19, 23)), (34.0, (5, 12, 17, 21)))
    for b, (start, chord) in enumerate(bars):
        rise = 0.5 + 0.12 * b
        add(choir_chord(chord, 3.9, 0.9, 1.1, 420 + 30 * b), start, rise)
        for k, i in enumerate((0, 1, 2, 3, 2, 3, 2, 1)):
            pluck(start + k * 0.4, chord[i] + 12, (0.34 if k else 0.44) + 0.02 * b, -0.35 + 0.1 * k)
    for at, semis, seconds in ((22.8, 28, 1.5), (24.4, 29, 1.7), (26.0, 26, 1.5), (27.6, 28, 2.4), (30.8, 31, 1.6), (32.4, 26, 1.5), (34.0, 29, 1.6), (35.6, 28, 1.5)):
        reed(at, semis, seconds, 0.17)
    # La cadence, puis une seule note.
    add(choir_chord((7, 14, 19, 23), 1.9, 0.4, 0.7, 600), 37.2, 0.9)
    add(choir_chord((0, 7, 12, 16, 24), 4.4, 0.4, 3.0, 640), 38.8, 1.05)
    add(drum_dum(2.0), 38.8, 0.4)
    pluck(38.8, 12, 0.6)
    pluck(42.6, 24, 0.5)

    tail = np.clip((ENDING_SECONDS - np.arange(n) / SR) / 1.0, 0.0, 1.0)
    return np.tanh(out * 0.9) * tail[:, None]


def breath(seconds=1.7):
    """Sisyphe souffle : une longue expiration, bouche ouverte."""
    n = int(SR * seconds)
    t = np.arange(n) / SR
    air = fft_filter(rng.normal(size=n), lambda f: np.exp(-0.5 * ((f - 900) / 420) ** 2) + 0.5 * np.exp(-0.5 * ((f - 2100) / 700) ** 2))
    return air * np.minimum(1.0, t / 0.18) * np.exp(-t * 1.9) * np.clip((seconds - t) / 0.3, 0.0, 1.0)


def main(out_dir, only=()):
    os.makedirs(out_dir, exist_ok=True)
    jobs = {
        "amb_breeze": (amb_breeze, 3),
        "amb_cicadas": (amb_cicadas, 3),
        "amb_crickets": (amb_crickets, 3),
        "amb_high_wind": (amb_high_wind, 3),
        "owl": (owl, 3),
        "aulos_drone": (aulos_drone, 4),
        "aulos_note": (aulos_note, 4),
        "drum_dum": (drum_dum, 4),
        "drum_tek": (drum_tek, 4),
        "fall_thud": (fall_thud, 4),
        "rock_crash": (rock_crash, 4),
    }
    for v in range(1, 5):
        jobs["bird_%d" % v] = ((lambda v=v: bird(v)), 3)
    for name, freq in (("lyre_d3", 146.83), ("lyre_a3", 220.0), ("lyre_d4", 293.66)):
        jobs[name] = ((lambda f=freq: lyre(f)), 4)
    jobs["revolt_cry"] = (revolt_cry, 4)
    jobs["chorus_swell"] = (chorus_swell, 4)
    jobs["breath"] = (breath, 3)
    jobs["ending_theme"] = (ending_theme, 4)
    for name, (fn, q) in jobs.items():
        if only and name not in only:
            continue
        write_ogg(os.path.join(out_dir, name + ".ogg"), fn(), q)
        print("écrit", name)


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "SISYPHUS_V9_2/assets/audio", sys.argv[2:])
