"""Kriging（通常 Kriging：Ordinary）と Universal Kriging。PyKrige 1.7.3 と同じ計算（MATLAB 版 alignest.models.kriging* と同じ）。

バリオグラムのモデルと当てはめ方は PyKrige の既定に合わせる（d は説明変数空間の距離、psill は sill − nugget）。
- linear      : γ(d) = slope·d + nugget
- power       : γ(d) = scale·d^exponent + nugget（0 < exponent < 2）
- gaussian    : γ(d) = psill·(1 − exp(−d² / (range·4/7)²)) + nugget
- exponential : γ(d) = psill·(1 − exp(−d / (range/3))) + nugget
- spherical   : γ(d) = psill·(3d/(2·range) − d³/(2·range³)) + nugget（d ≤ range）、psill + nugget（d > range）
経験バリオグラムは距離の範囲を nlags（既定6）個の等幅の区間に分けた平均で、通常・Universal とも計測値そのもので求める。
当てはめは scipy の least_squares（soft_l1 損失、PyKrige と同じ初期値・範囲・既定の止め方）。

連立方程式も PyKrige と同じ形（−γ の行列の対角は 0、Universal のドリフトは regional_linear＝各座標の1次の項、
最後に不偏の条件）で作り、通常の逆行列で解く。座標は学習点の各列の (最大 + 最小)/2 で引いて足し戻す（PyKrige の
異方性の補正と同じ丸め）。評価点が学習点と重なる（距離 ≤ 1e-10）ときは exact_values=True と同じく計測値を返す。

数値の安定化（PyKrige には無い）：連立方程式の行列の逆条件数（1-ノルム）が 1e-10 より小さいとき（ナゲットが 0 に
近い Gaussian など）、ナゲットに行列の中の γ の最大値の 1e-6 倍を足して解き直す。
有効自由度は、学習点を exact_values=False（ナゲットを測定誤差とみなす）で推定する平滑化行列のトレース。
"""
from __future__ import annotations

from dataclasses import dataclass

import numpy as np
from scipy.optimize import least_squares
from scipy.spatial.distance import cdist, pdist

VARIOGRAMS = ("linear", "gaussian", "power", "exponential", "spherical")
KRIGING_TYPES = ("ordinary", "universal")
ZERO_DISTANCE = 1e-10       # PyKrige の eps（評価点が学習点と重なるとみなす距離）
STABILIZE_RCOND = 1e-10     # これより逆条件数が小さい連立方程式は安定化する
JITTER_RELATIVE = 1e-6      # 安定化でナゲットに足す値（γ の最大値に対する割合）


def variogram_function(model: str, params: np.ndarray, distance: np.ndarray, include_nugget: bool = True) -> np.ndarray:
    nugget = float(params[-1]) if include_nugget else 0.0
    if model == "linear":
        return float(params[0]) * distance + nugget
    if model == "power":
        return float(params[0]) * distance ** float(params[1]) + nugget
    if model == "gaussian":
        return float(params[0]) * (1.0 - np.exp(-(distance**2.0) / (float(params[1]) * 4.0 / 7.0) ** 2.0)) + nugget
    if model == "exponential":
        return float(params[0]) * (1.0 - np.exp(-distance / (float(params[1]) / 3.0))) + nugget
    if model == "spherical":
        psill, range_ = float(params[0]), float(params[1])
        return np.piecewise(
            distance,
            [distance <= range_, distance > range_],
            [lambda x: psill * ((3.0 * x) / (2.0 * range_) - (x**3.0) / (2.0 * range_**3.0)) + nugget, psill + nugget],
        )
    raise ValueError(f"バリオグラムは {VARIOGRAMS} のいずれか: {model}")


def _fit_variogram(model: str, lags: np.ndarray, semivariance: np.ndarray) -> np.ndarray:
    """PyKrige の _calculate_variogram_model と同じ初期値・範囲・損失で当てはめる（weight=False）。"""
    s_min, s_max = float(np.min(semivariance)), float(np.max(semivariance))
    lag_span = float(np.max(lags) - np.min(lags))
    if not (lag_span > 0 and s_max > 0):   # 縮退（区間が1つ・値がすべて 0）：PyKrige では当てはめられない
        lag_span, s_max = max(lag_span, 1e-12), max(s_max, 1e-12)
    if model == "linear":
        x0 = [(s_max - s_min) / lag_span, s_min]
        bounds = ([0.0, 0.0], [np.inf, s_max])
    elif model == "power":
        x0 = [(s_max - s_min) / lag_span, 1.1, s_min]
        bounds = ([0.0, 0.001, 0.0], [np.inf, 1.999, s_max])
    else:
        x0 = [s_max - s_min, 0.25 * float(np.max(lags)), s_min]
        bounds = ([0.0, 0.0, 0.0], [10.0 * s_max, max(float(np.max(lags)), 1e-12), s_max])
    x0 = np.clip(np.asarray(x0, dtype=float), bounds[0], bounds[1])

    def residuals(params):
        return variogram_function(model, params, lags) - semivariance

    return least_squares(residuals, x0, bounds=bounds, loss="soft_l1").x


@dataclass
class KrigingResult:
    prediction: np.ndarray
    edf: float
    params: np.ndarray
    stabilized: bool = False


class Kriging:
    """学習点・評価点を固定した Kriging（目的変数だけ差し替える）。"""

    def __init__(self, train: np.ndarray, test: np.ndarray, kriging_type: str, variogram: str, nlags: int = 6):
        if kriging_type not in KRIGING_TYPES:
            raise ValueError(f"Kriging の種類は {KRIGING_TYPES} のいずれか: {kriging_type}")
        if variogram not in VARIOGRAMS:
            raise ValueError(f"バリオグラムは {VARIOGRAMS} のいずれか: {variogram}")
        self.kriging_type = kriging_type
        self.variogram = variogram
        center = (np.amax(train, axis=0) + np.amin(train, axis=0)) / 2.0
        train = (train - center) + center
        test = (test - center) + center
        n = train.shape[0]
        self.n = n
        self.dist = cdist(train, train)
        self.dist_test = cdist(test, train)
        self.coincident = self.dist_test <= ZERO_DISTANCE
        if kriging_type == "ordinary":
            self.drift = np.zeros((n, 0))
            self.drift_test = np.zeros((test.shape[0], 0))
        else:
            self.drift = train
            self.drift_test = test
        # 経験バリオグラムの区間（PyKrige と同じ：最小〜最大距離を nlags 等分、最後の端は +0.001）
        self.pair_distance = pdist(train)
        d_min, d_max = float(self.pair_distance.min()), float(self.pair_distance.max())
        dd = (d_max - d_min) / nlags
        self.bins = [d_min + k * dd for k in range(nlags)] + [d_max + 0.001]
        self.nlags = nlags
        self.pair_i, self.pair_j = np.triu_indices(n, k=1)

    def empirical_variogram(self, values: np.ndarray) -> tuple[np.ndarray, np.ndarray]:
        semi = 0.5 * (values[self.pair_i] - values[self.pair_j]) ** 2
        lags, semivariance = [], []
        for lag in range(self.nlags):
            in_bin = (self.pair_distance >= self.bins[lag]) & (self.pair_distance < self.bins[lag + 1])
            if np.any(in_bin):
                lags.append(float(np.mean(self.pair_distance[in_bin])))
                semivariance.append(float(np.mean(semi[in_bin])))
        return np.array(lags), np.array(semivariance)

    def _system(self, params: np.ndarray) -> tuple[np.ndarray, float]:
        n, k = self.n, self.drift.shape[1]
        gamma = variogram_function(self.variogram, params, self.dist)
        np.fill_diagonal(gamma, 0.0)
        a = np.zeros((n + k + 1, n + k + 1))
        a[:n, :n] = -gamma
        a[:n, n : n + k] = self.drift
        a[n : n + k, :n] = self.drift.T
        a[:n, -1] = 1.0
        a[-1, :n] = 1.0
        return a, float(gamma.max())

    def fit_predict(self, y: np.ndarray, params: np.ndarray | None = None) -> KrigingResult:
        if params is None:
            lags, semivariance = self.empirical_variogram(y)
            params = _fit_variogram(self.variogram, lags, semivariance)
        params = np.asarray(params, dtype=float)
        solve_params = params.copy()
        a, gamma_max = self._system(solve_params)
        stabilized = not (1.0 / np.linalg.cond(a, 1) >= STABILIZE_RCOND)
        if stabilized:
            solve_params[-1] += JITTER_RELATIVE * max(gamma_max, np.finfo(float).eps)
            a, _ = self._system(solve_params)
        try:
            inverse = np.linalg.inv(a)
            if not np.all(np.isfinite(inverse)):
                raise np.linalg.LinAlgError("non-finite")
        except np.linalg.LinAlgError:
            inverse = np.linalg.pinv(a)
        n = self.n
        gamma_test = variogram_function(self.variogram, solve_params, self.dist_test)
        gamma_test[self.coincident] = 0.0   # exact_values=True
        rhs_test = np.vstack([-gamma_test.T, self.drift_test.T, np.ones((1, gamma_test.shape[0]))])
        prediction = np.sum((inverse @ rhs_test)[:n] * y[:, None], axis=0)
        # 学習点の平滑化行列（exact_values=False：自分自身との γ はナゲット）
        gamma_self = variogram_function(self.variogram, solve_params, self.dist)
        np.fill_diagonal(gamma_self, solve_params[-1])
        rhs_train = np.vstack([-gamma_self, self.drift.T, np.ones((1, n))])
        smoother = (inverse @ rhs_train)[:n].T
        return KrigingResult(prediction, float(np.trace(smoother)), params, stabilized)
