#!/usr/bin/env python3
"""Audit 4-frame 64x64 sprite strips for frame-to-frame silhouette/color boiling and optionally rebuild outliers."""

from __future__ import annotations

import argparse
import glob
import os
from typing import List, Tuple

import numpy as np
from PIL import Image


def _frame_metrics(cells: List[np.ndarray]) -> Tuple[int, List[float], List[float]]:
    """Return (median_idx, silhouette_deltas, color_deltas) relative to the medoid frame."""
    n = len(cells)
    masks = [c[:, :, 3] > 20 for c in cells]
    sil_diffs = np.zeros((n, n), dtype=np.float32)
    col_diffs = np.zeros((n, n), dtype=np.float32)

    for i in range(n):
        for j in range(i + 1, n):
            union = np.logical_or(masks[i], masks[j])
            inter = np.logical_and(masks[i], masks[j])
            u_count = max(1, int(union.sum()))
            iou_loss = 1.0 - float(inter.sum()) / float(u_count)
            sil_diffs[i, j] = sil_diffs[j, i] = iou_loss

            if int(inter.sum()) > 0:
                rgb_i = cells[i][inter][:, :3].astype(np.float32)
                rgb_j = cells[j][inter][:, :3].astype(np.float32)
                # Normalized mean L1 RGB difference inside overlapping opaque pixels
                cdiff = float(np.abs(rgb_i - rgb_j).mean() / 255.0)
            else:
                cdiff = 1.0
            col_diffs[i, j] = col_diffs[j, i] = cdiff

    combined = sil_diffs * 0.7 + col_diffs * 0.3
    medoid_idx = int(np.argmin(combined.mean(axis=1)))
    return medoid_idx, [float(sil_diffs[medoid_idx, k]) for k in range(n)], [float(col_diffs[medoid_idx, k]) for k in range(n)]


def _shift_cell_x(cell: np.ndarray, dx: int) -> np.ndarray:
    """Shift a 64x64 RGBA cell horizontally by dx pixels without wrapping."""
    if dx == 0:
        return cell.copy()
    out = np.zeros_like(cell)
    if dx > 0:
        out[:, dx:] = cell[:, :-dx]
    else:
        out[:, :dx] = cell[:, -dx:]
    return out


def _rebuild_strip(cells: List[np.ndarray], medoid_idx: int, sil_deltas: List[float], col_deltas: List[float]) -> np.ndarray:
    """Rebuild a boiling 4-frame strip using cohesive stride order [neutral, stride_1, neutral, stride_2]."""
    scores = [sil_deltas[i] * 0.75 + col_deltas[i] * 0.25 for i in range(len(cells))]
    ranked = sorted(range(len(cells)), key=lambda i: scores[i])
    best_neutral = cells[medoid_idx]
    clean_alts = [i for i in ranked if i != medoid_idx and sil_deltas[i] <= 0.18 and col_deltas[i] <= 0.14]
    if len(clean_alts) >= 2:
        stride_1 = cells[clean_alts[0]]
        stride_2 = cells[clean_alts[1]]
    elif len(clean_alts) == 1:
        stride_1 = cells[clean_alts[0]]
        stride_2 = _shift_cell_x(best_neutral, -1)
    else:
        stride_1 = _shift_cell_x(best_neutral, 1)
        stride_2 = _shift_cell_x(best_neutral, -1)
    rebuilt = np.concatenate([best_neutral, stride_1, best_neutral, stride_2], axis=1)
    return rebuilt


def main() -> None:
    parser = argparse.ArgumentParser(description="Audit and optionally stabilize 64x64 sprite walk strips.")
    parser.add_argument("--apply", action="store_true", help="Rewrite flagged strips with cohesive stride frames.")
    parser.add_argument("--threshold", type=float, default=0.62, help="Silhouette/color delta threshold (default: 0.62).")
    args = parser.parse_args()

    paths = sorted(glob.glob("assets/textures/custom/*_walk_*.png"))
    flagged = 0
    for path in paths:
        im = Image.open(path).convert("RGBA")
        arr = np.array(im)
        cell_size = arr.shape[0]
        n = arr.shape[1] // cell_size
        cells = [arr[:, i * cell_size : (i + 1) * cell_size] for i in range(n)]
        medoid_idx, sil_d, col_d = _frame_metrics(cells)
        max_sil = max(sil_d)
        max_col = max(col_d)
        worst = max(max_sil, max_col)
        status = "FLAG" if worst > args.threshold else "OK  "
        if worst > args.threshold:
            flagged += 1
            if args.apply:
                rebuilt = _rebuild_strip(cells, medoid_idx, sil_d, col_d)
                Image.fromarray(rebuilt, mode="RGBA").save(path)
                status = "FIX "
        print(
            f"{status} {os.path.basename(path):34s} medoid={medoid_idx} "
            f"max_sil={max_sil:.3f} max_col={max_col:.3f}"
        )
    print(f"Audited {len(paths)} strips; flagged={flagged}, applied={args.apply}.")


if __name__ == "__main__":
    main()
