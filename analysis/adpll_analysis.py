import pandas as pd
import numpy as np
import matplotlib.pyplot as plt

# ============================================================
# Configuration
# ============================================================

csv_filename = r"F:\ADPLL_Un-Final.xpr\ADPLL\ADPLL.sim\sim_1\behav\xsim\adpll_system_data.csv"

TARGET_FREQ_GHZ = 1.0
LOCK_TOL = 0.01
LOCK_WINDOW = 20

# ============================================================
# Load CSV
# ============================================================

try:
    df = pd.read_csv(csv_filename)
except FileNotFoundError:
    print("CSV file not found.")
    raise SystemExit

df.columns = df.columns.str.strip()

required = ["Time_ps", "clk_ref", "clk_adpll", "clk_fdbck", "dwc_out"]

for col in required:
    if col not in df.columns:
        print(f"Missing column: {col}")
        raise SystemExit

# ============================================================
# Preserve original values for diagnostics
# ============================================================

original_clk = df["clk_adpll"].astype(str)

print("\n========== clk_adpll value counts ==========")
print(original_clk.value_counts(dropna=False))
print("============================================\n")

# ============================================================
# Convert logic columns
# ============================================================

logic_cols = ["clk_ref", "clk_adpll", "clk_fdbck"]

for col in logic_cols:
    df[col] = (
        df[col]
        .astype(str)
        .str.strip()
        .replace({
            "x": np.nan,
            "X": np.nan,
            "z": np.nan,
            "Z": np.nan,
            "": np.nan
        })
    )

    df[col] = pd.to_numeric(df[col], errors="coerce")

# ============================================================
# Frequency Detection
# ============================================================

clk = df["clk_adpll"]
time = df["Time_ps"]

valid = clk.notna()

clk = clk[valid]
time = time[valid]

frequency_available = False
lock_time = None
avg_locked = None
jitter = None

if len(clk) > 2:

    transitions = clk.diff()

    rising = transitions == 1

    posedge_times = time[rising].to_numpy()

    print("Detected Rising Edges :", len(posedge_times))

    if len(posedge_times) >= 2:

        periods = np.diff(posedge_times)

        good = periods > 0

        periods = periods[good]

        if len(periods) > 0:

            freq_times = (posedge_times[:-1] + posedge_times[1:]) / 2
            freq_times = freq_times[good]

            frequencies = 1000.0 / periods

            frequency_available = True

            within = np.abs(frequencies - TARGET_FREQ_GHZ) < LOCK_TOL

            for i in range(len(within) - LOCK_WINDOW):
                if np.all(within[i:i + LOCK_WINDOW]):
                    lock_time = freq_times[i] / 1000
                    break

            if lock_time is not None:
                start = np.where(freq_times / 1000 >= lock_time)[0][0]
                avg_locked = np.mean(frequencies[start:])
                jitter = np.std(frequencies[start:])
            else:
                avg_locked = np.mean(frequencies)
                jitter = np.std(frequencies)

# ============================================================
# Diagnostics
# ============================================================

print("\n==================== SUMMARY ====================")

if not frequency_available:

    unique = set(original_clk.str.lower().dropna())

    if unique <= {"0", "x"}:
        print("clk_adpll never reaches logic HIGH.")
        print("Clock appears stuck LOW or unknown.")
    elif unique <= {"1", "x"}:
        print("clk_adpll appears stuck HIGH.")
    elif unique == {"x"}:
        print("clk_adpll is entirely UNKNOWN.")
    else:
        print("Clock transitions are insufficient for frequency calculation.")

else:

    print(f"Minimum Frequency : {frequencies.min():.6f} GHz")
    print(f"Maximum Frequency : {frequencies.max():.6f} GHz")
    print(f"Average Frequency : {frequencies.mean():.6f} GHz")

    if lock_time is not None:
        print(f"Estimated Lock Time : {lock_time:.3f} ns")
    else:
        print("Lock not detected")

    print(f"Average Locked Frequency : {avg_locked:.6f} GHz")
    print(f"Frequency Jitter : {jitter:.6f} GHz")

print("=================================================\n")

# ============================================================
# Plotting
# ============================================================

fig, axes = plt.subplots(3, 1, figsize=(12, 9))

fig.suptitle("ADPLL Structural Simulation Analysis", fontsize=15)

# ------------------------------------------------------------
# Frequency Plot
# ------------------------------------------------------------

if frequency_available:

    axes[0].plot(
        freq_times / 1000,
        frequencies,
        marker='.',
        linewidth=1.5,
        label="Measured Frequency"
    )

    axes[0].axhline(
        TARGET_FREQ_GHZ,
        color="red",
        linestyle="--",
        label="Target"
    )

    if lock_time is not None:
        axes[0].axvline(
            lock_time,
            color="green",
            linestyle="--",
            label="Lock"
        )

    axes[0].set_ylabel("Frequency (GHz)")
    axes[0].legend()

else:

    axes[0].text(
        0.5,
        0.5,
        "Frequency cannot be computed.\nNo valid rising edges detected.",
        ha="center",
        va="center",
        fontsize=12
    )

    axes[0].set_xticks([])
    axes[0].set_yticks([])

axes[0].grid(True)

# ------------------------------------------------------------
# DWC
# ------------------------------------------------------------

axes[1].step(
    df["Time_ps"] / 1000,
    df["dwc_out"],
    where="post",
    linewidth=1.3
)

axes[1].set_ylabel("DWC")
axes[1].set_title("Digital Word Control")
axes[1].grid(True)

# ------------------------------------------------------------
# Clock Comparison
# ------------------------------------------------------------

plot = df.copy()

plot["clk_ref"] = plot["clk_ref"].fillna(0)
plot["clk_fdbck"] = plot["clk_fdbck"].fillna(0)

step = max(1, len(plot) // 3000)

axes[2].step(
    plot["Time_ps"].iloc[::step] / 1000,
    plot["clk_ref"].iloc[::step],
    where="post",
    label="clk_ref"
)

axes[2].step(
    plot["Time_ps"].iloc[::step] / 1000,
    plot["clk_fdbck"].iloc[::step] + 1.3,
    where="post",
    label="clk_fdbck"
)

axes[2].set_ylim(-0.2, 2.5)
axes[2].set_yticks([0, 1, 1.3, 2.3])
axes[2].set_yticklabels(["0", "1", "0", "1"])
axes[2].set_xlabel("Time (ns)")
axes[2].set_ylabel("Logic")
axes[2].legend()
axes[2].grid(True)

plt.tight_layout()

plt.savefig(
    "adpll_performance_metrics.png",
    dpi=600,
    bbox_inches="tight"
)

print("Saved figure as adpll_performance_metrics.png")

plt.show()