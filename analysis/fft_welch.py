import argparse
import sys
import numpy as np
import matplotlib
import matplotlib.pyplot as plt

try:
    from scipy.signal import get_window, detrend, welch
    _HAVE_SCIPY = True
except ImportError:
    _HAVE_SCIPY = False


def load_periods_ps(path):
    periods = np.loadtxt(path)
    if periods.ndim != 1 or periods.size == 0:
        raise ValueError(f"Expected a single column of period values in {path}")
    return periods


def suggest_lock_index(periods_ps, chunk=200):
    n = len(periods_ps)
    if n < chunk * 4:
        return 0
    n_chunks = n // chunk
    stds = np.array([np.std(periods_ps[i * chunk:(i + 1) * chunk])
                      for i in range(n_chunks)])
    final_std = np.median(stds[-max(3, n_chunks // 10):])
    settled = np.where(stds <= 1.5 * final_std + 1e-12)[0]
    if len(settled) == 0:
        return 0
    return int(settled[0] * chunk)


def main():
    ap = argparse.ArgumentParser(description=__doc__,
                                 formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("period_file", nargs="?", default="dco_periods.txt",
                    help="Path to the period log written by the testbench")
    ap.add_argument("--discard-frac", type=float, default=None,
                    help="Fraction of samples to drop from the start as lock transient.")
    ap.add_argument("--start", type=int, default=None,
                    help="Manually set the steady-state start sample index.")
    ap.add_argument("--window", default="blackmanharris",
                    choices=["blackmanharris", "hann", "blackman", "rect"],
                    help="Window applied before FFT (default: blackmanharris)")
    ap.add_argument("--out", default="adpll_noise_shaping_fft.png",
                    help="Output PNG filename")
    ap.add_argument("--no-show", action="store_true",
                    help="Save the plot but don't try to open an interactive window")
    ap.add_argument("--nperseg", type=int, default=2**14,
                    help="Welch segment length for the phase-noise PSD (default: 16384). "
                         "Smaller = smoother but less low-frequency resolution.")
    ap.add_argument("--xlim-low", type=float, default=None,
                    help="Optional lower x-axis limit (Hz) for the phase-noise plot, "
                         "e.g. 1e4, to zoom past the flicker/DC region.")
    ap.add_argument("--xlim-high", type=float, default=None,
                    help="Optional upper x-axis limit (Hz) for the phase-noise plot, "
                         "e.g. 1e8, to zoom in on the shaping region before NTF fold-back.")
    args = ap.parse_args()

    if args.no_show:
        matplotlib.use("Agg")

    periods_ps_full = load_periods_ps(args.period_file)
    n_total = len(periods_ps_full)
    print(f"Loaded {n_total} period samples from {args.period_file}")

    # ---- Determine Steady-State Region ----
    if args.start is not None:
        start = args.start
    elif args.discard_frac is not None:
        start = int(n_total * args.discard_frac)
    else:
        start = suggest_lock_index(periods_ps_full)
        print(f"Auto-detected steady-state start index: {start}")

    periods_ps = periods_ps_full[start:]
    n = len(periods_ps)
    if n < 256:
        raise RuntimeError(f"Only {n} steady-state samples remain after discarding transient.")

    # ---- Convert to Frequency & Time ----
    T = periods_ps * 1e-12                  # seconds
    f_inst = 1.0 / T                        # Hz, instantaneous DCO frequency
    F0 = np.mean(f_inst)                    # target fractional carrier frequency
    T0 = 1.0 / F0                           # nominal clock period (s)

    print(f"Steady-state samples used   : {n}")
    print(f"Mean DCO period             : {T0*1e12:.4f} ps")
    print(f"Target fractional frequency : {F0/1e6:.6f} MHz")
    print(f"Period std-dev (jitter)     : {np.std(periods_ps):.4f} ps")

    Fs = F0                                 # effective sample rate

    # ---- Window ----
    if args.window == "rect":
        win = np.ones(n)
    elif _HAVE_SCIPY and args.window != "hann":
        win = get_window(args.window, n)
    elif args.window == "hann":
        win = np.hanning(n)
    else:
        win = np.blackman(n)

    win_gain = np.sum(win) / n

    # ---- GRAPH 2 (Original Instantaneous Frequency FFT) ----
    FF = np.fft.rfft(f_inst * win)
    freqs = np.fft.rfftfreq(n, d=1.0 / Fs)
    FF_mag = np.abs(FF) / (n * win_gain)
    FF_db = 20 * np.log10(FF_mag + 1e-30)
    FF_dbc = FF_db - FF_db[0]

    # ---- GRAPH 3 (WELCH-AVERAGED PHASE NOISE PSD) ----
    dt = T - T0                             # timing deviation per cycle
    phase_error = 2.0 * np.pi * np.cumsum(dt) / T0  # phase error in radians

    # Remove floating-point accumulator drift
    if _HAVE_SCIPY:
        phase_error_clean = detrend(phase_error, type='linear')
    else:
        x = np.arange(len(phase_error))
        p = np.polyfit(x, phase_error, 1)
        phase_error_clean = phase_error - np.polyval(p, x)

    if not _HAVE_SCIPY:
        raise RuntimeError("scipy is required for Welch's method (pip install scipy --break-system-packages)")

    nperseg = min(args.nperseg, n)
    win_name = "rect" if args.window == "rect" else args.window
    f_p, psd_phi = welch(phase_error_clean, fs=Fs, window=win_name,
                          nperseg=nperseg, noverlap=nperseg // 2,
                          scaling='density')

    # Phase Noise L(f) in dBc/Hz = 10 * log10( S_phi(f) / 2 )
    L_f = 10 * np.log10(psd_phi / 2.0 + 1e-30)

    valid = f_p > 0
    f_p = f_p[valid]
    L_p = L_f[valid]

    # ---- Plotting ----
    fig, axes = plt.subplots(3, 1, figsize=(10, 11))

    # (a) Diagnostic: Period vs Sample Index
    ax0 = axes[0]
    ax0.plot(np.arange(n_total), periods_ps_full, lw=0.5, color="tab:gray")
    ax0.axvline(start, color="tab:red", ls="--", lw=1,
                label=f"steady-state start (n={start})")
    ax0.set_title("Diagnostic: DCO Period vs. Cycle Index (lock transient check)")
    ax0.set_xlabel("Sample index")
    ax0.set_ylabel("Period (ps)")
    ax0.legend(fontsize=8)
    ax0.grid(True, alpha=0.3)

    # (b) Full Spectrum of f_inst
    ax1 = axes[1]
    ax1.plot(freqs / 1e6, FF_dbc, lw=0.8, color="tab:blue")
    ax1.scatter([0], [0], color="tab:blue", zorder=5)
    ax1.annotate(f"Target fractional frequency\n{F0/1e6:.4f} MHz  (0 dBc)",
                 xy=(0, 0), xytext=(0.12 * (freqs[-1] / 1e6), -8),
                 arrowprops=dict(arrowstyle="->"), fontsize=9)
    ax1.set_title("DCO Instantaneous-Frequency Spectrum")
    ax1.set_xlabel("Offset from Carrier (MHz)")
    ax1.set_ylabel("Magnitude (dBc)")
    ax1.grid(True, alpha=0.3)

    # (c) Welch-Averaged Phase Noise Spectrum L(f)
    ax2 = axes[2]
    ax2.semilogx(f_p, L_p, lw=1.0, color="tab:red",
                 label="Phase Noise L(f) [dBc/Hz] (Welch)")

    # Dynamic reference line positioning based on plot range
    if len(f_p) > 10:
        anchor_idx = len(f_p) // 10
        ref_40 = 40 * np.log10(f_p / f_p[anchor_idx]) + L_p[anchor_idx]
        ref_20 = 20 * np.log10(f_p / f_p[anchor_idx]) + L_p[anchor_idx]
        ax2.semilogx(f_p, ref_40, ":", lw=1, color="black", label="40 dB/decade reference (2nd-order Phase)")
        ax2.semilogx(f_p, ref_20, "--", lw=1, color="gray", label="20 dB/decade reference")

    ax2.set_title("Quantization Phase Noise Spectrum L(f) (Welch-averaged)")
    ax2.set_xlabel("Offset Frequency (Hz, log scale)")
    ax2.set_ylabel("Phase Noise L(f) (dBc/Hz)")

    # X-axis limits: manual override if given, else auto full range
    xlo = args.xlim_low if args.xlim_low is not None else f_p[0]
    xhi = args.xlim_high if args.xlim_high is not None else Fs / 2.0
    ax2.set_xlim(xlo, xhi)

    ax2.legend(fontsize=8)
    ax2.grid(True, which="both", alpha=0.3)

    fig.tight_layout()
    fig.savefig(args.out, dpi=200)
    print(f"Saved plot -> {args.out}")

    if not args.no_show:
        try:
            plt.show()
        except Exception:
            pass


if __name__ == "__main__":
    main()