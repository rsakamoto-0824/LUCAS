"""MATLAB 版の Kriging を PyKrige 1.7.3 と点ごとに照合するための基準値を JSON に書き出す。

入力は python_reference.json の模擬データ（Wafer 3枚・10 Shot と 20 Shot の計画）。学習点は計画の Shot の Mark、
評価点はそれ以外の Mark。説明変数は MATLAB の alignest.basis.distanceFeatures と同じく Wafer 半径で割った座標で、
XY は (x, y) の2次元（OrdinaryKriging・UniversalKriging）、XYR は (x, y, r) の3次元（OrdinaryKriging3D・
UniversalKriging3D）。設定は等方・ユークリッド距離・全学習点・nlags=6・weight=False。Universal のドリフトは
regional_linear（各座標の1次の項。不偏の条件の定数は PyKrige が足す）。

書き出すもの
- auto  ：PyKrige がバリオグラムを自動で当てはめたときの経験バリオグラム・係数・評価点の推定値
          （2 計画 × 2 説明変数 × 2 種類 × 5 バリオグラム × 3 Wafer × 2 成分 = 240 件）。
          rcond：PyKrige の連立方程式の行列の逆条件数（1-ノルム）。
          intrinsic：PyKrige 自身の当てはめの止め方（SciPy の ftol = xtol = gtol = 1e-8、評価 300 回まで）による
          推定値のぶれの目安。PyKrige の係数から止める条件を 1e-15 にして解き直した係数（tight_params）で
          推定したときの、推定値の差の最大値。
          roundoff：PyKrige の当てはめが丸め誤差でどれだけ変わるかの目安。経験バリオグラムに相対 4·eps の
          ずれ（符号は乱数）を加えて PyKrige と同じ当てはめをやり直し、推定値の差の最大値をとる（4 回）。
          intrinsic・roundoff が大きい例は、PyKrige 自身の結果がその程度までしか決まらない
- fixed ：係数を与えたときの推定値（Wafer 0 の 80 件）。係数は auto の係数を有効数字 4 桁に丸めた値。
          評価点の後ろに学習点の先頭 3 点を足し、exact_values=True の推定値と、その 3 点の exact_values=False の値
- pinv  ：pseudo_inv=True（scipy.linalg.pinv）の推定値。ナゲット 0 の Gaussian で連立方程式の条件が悪い例を含む

使い方（リポジトリの直下で。pykrige==1.7.3・numpy・scipy の入った Python）
    python matlab_app/tests/reference/make_pykrige_reference.py
"""
from __future__ import annotations

import json
from pathlib import Path

import numpy as np
import pykrige
import scipy
from pykrige.core import _calculate_variogram_model, _variogram_residuals
from pykrige.ok import OrdinaryKriging
from pykrige.ok3d import OrdinaryKriging3D
from pykrige.uk import UniversalKriging
from pykrige.uk3d import UniversalKriging3D
from scipy.optimize import least_squares

HERE = Path(__file__).resolve().parent
NLAGS = 6
VARIOGRAMS = ("linear", "power", "gaussian", "exponential", "spherical")
FAMILIES = ("OK", "UK")
FEATURES = ("XY", "XYR")
N_COINCIDENT = 3          # fixed の評価点に足す学習点の数（exact_values の確認用）
FIXED_DIGITS = 4          # fixed の係数の有効数字
FIXED_WAFER = 0
TIGHT = 1e-15             # intrinsic で解き直すときの止める条件
TIGHT_NFEV = 20000
PERTURB_RELATIVE = 4 * np.finfo(float).eps   # roundoff で経験バリオグラムに加えるずれ
N_PERTURB = 4
PERTURB_SEED = 20261203
PINV_CASES = (            # (計画, 説明変数, 種類, 成分, 係数)：ナゲット 0 の Gaussian（条件が悪い）と、普通の例
    ("20", "XY", "OK", 0, [60.0, 1.2, 0.0]),
    ("20", "XYR", "UK", 1, [60.0, 1.2, 0.0]),
    ("10", "XY", "UK", 0, [40.0, 0.8, 2.0]),
)


def round_significant(values, digits):
    return [float(f"{v:.{digits - 1}e}") for v in values]


def parameter_dict(variogram, params):
    if variogram == "linear":
        return {"slope": params[0], "nugget": params[1]}
    if variogram == "power":
        return {"scale": params[0], "exponent": params[1], "nugget": params[2]}
    return {"psill": params[0], "range": params[1], "nugget": params[2]}


def krige(train, test, values, family, variogram, params=None, exact=True, pseudo_inv=False):
    if train.shape[1] == 2:
        cls = OrdinaryKriging if family == "OK" else UniversalKriging
    else:
        cls = OrdinaryKriging3D if family == "OK" else UniversalKriging3D
    drift = {} if family == "OK" else {"drift_terms": ["regional_linear"]}
    model = cls(*train.T, values, variogram_model=variogram,
                variogram_parameters=None if params is None else parameter_dict(variogram, params),
                nlags=NLAGS, weight=False, exact_values=exact, pseudo_inv=pseudo_inv, **drift)
    prediction, _ = model.execute("points", *test.T)
    return np.asarray(prediction, dtype=float), model


def tight_params(model):
    """PyKrige の係数から、止める条件を厳しくして当てはめ直した係数（PyKrige と同じ上下限・損失）。"""
    lags, semi, variogram = model.lags, model.semivariance, model.variogram_model
    if variogram == "linear":
        bounds = ([0.0, 0.0], [np.inf, np.amax(semi)])
    elif variogram == "power":
        bounds = ([0.0, 0.001, 0.0], [np.inf, 1.999, np.amax(semi)])
    else:
        bounds = ([0.0, 0.0, 0.0], [10.0 * np.amax(semi), np.amax(lags), np.amax(semi)])
    start = np.clip(np.asarray(model.variogram_model_parameters, dtype=float), bounds[0], bounds[1])
    result = least_squares(_variogram_residuals, start, bounds=bounds, loss="soft_l1", ftol=TIGHT, xtol=TIGHT,
                           gtol=TIGHT, max_nfev=TIGHT_NFEV, args=(lags, semi, model.variogram_function, False))
    return result.x.tolist()


def roundoff_spread(model, train, test, values, family, variogram, prediction, rng):
    """経験バリオグラムを丸め誤差ほどずらして当てはめ直したときの、推定値の差の最大値。"""
    worst = 0.0
    for _ in range(N_PERTURB):
        signs = rng.choice([-1.0, 1.0], size=model.semivariance.shape)
        semi = model.semivariance * (1.0 + PERTURB_RELATIVE * signs)
        params = _calculate_variogram_model(model.lags, semi, variogram, model.variogram_function, False)
        moved, _ = krige(train, test, values, family, variogram, list(map(float, params)))
        worst = max(worst, float(np.max(np.abs(moved - prediction))))
    return worst


def reciprocal_condition(model, family, n, n_dims):
    if family == "OK":
        a = model._get_kriging_matrix(n)
    else:
        a = model._get_kriging_matrix(n, n + n_dims)
    return float(1.0 / np.linalg.cond(a, 1))


def main():
    reference = json.loads((HERE / "python_reference.json").read_text(encoding="utf-8"))
    layout = reference["layout"]
    radius = layout["wafer_radius_mm"]
    x = (np.asarray(layout["Xmm"]) + np.asarray(layout["markXmm"])) / radius
    y = (np.asarray(layout["Ymm"]) + np.asarray(layout["markYmm"])) / radius
    features = {"XY": np.column_stack([x, y]), "XYR": np.column_stack([x, y, np.hypot(x, y)])}
    shot_index = np.asarray(layout["shot_index"])
    auto, fixed, pinv = [], [], []
    rng = np.random.default_rng(PERTURB_SEED)
    for level, item in reference["levels"].items():
        train_mask = np.isin(shot_index, item["shot_indices"])
        for feature in FEATURES:
            train, test = features[feature][train_mask], features[feature][~train_mask]
            test_plus = np.vstack([test, train[:N_COINCIDENT]])
            for family in FAMILIES:
                for variogram in VARIOGRAMS:
                    for wafer in range(len(reference["wafers"])):
                        measured = np.asarray(reference["wafers"][wafer]["measured"])
                        for axis in range(2):
                            values = measured[train_mask, axis]
                            prediction, model = krige(train, test, values, family, variogram)
                            params = np.asarray(model.variogram_model_parameters, dtype=float)
                            tight = tight_params(model)
                            tight_prediction, _ = krige(train, test, values, family, variogram, tight)
                            case = {"level": level, "feature": feature, "family": family, "variogram": variogram,
                                    "wafer": wafer, "axis": axis}
                            auto.append({**case, "lags": np.asarray(model.lags).tolist(),
                                         "semivariance": np.asarray(model.semivariance).tolist(),
                                         "params": params.tolist(), "prediction": prediction.tolist(),
                                         "rcond": reciprocal_condition(model, family, *train.shape),
                                         "tight_params": tight,
                                         "intrinsic": float(np.max(np.abs(tight_prediction - prediction))),
                                         "roundoff": roundoff_spread(model, train, test, values, family, variogram,
                                                                     prediction, rng)})
                            if wafer != FIXED_WAFER:
                                continue
                            given = round_significant(params.tolist(), FIXED_DIGITS)
                            exact, _ = krige(train, test_plus, values, family, variogram, given, exact=True)
                            smooth, _ = krige(train, test_plus[-N_COINCIDENT:], values, family, variogram, given,
                                              exact=False)
                            fixed.append({**case, "params": given, "prediction": exact.tolist(),
                                          "prediction_not_exact": smooth.tolist()})
    for level, feature, family, axis, given in PINV_CASES:
        train_mask = np.isin(shot_index, reference["levels"][level]["shot_indices"])
        train, test = features[feature][train_mask], features[feature][~train_mask]
        values = np.asarray(reference["wafers"][0]["measured"])[train_mask, axis]
        prediction, _ = krige(train, test, values, family, "gaussian", given, pseudo_inv=True)
        pinv.append({"level": level, "feature": feature, "family": family, "variogram": "gaussian", "wafer": 0,
                     "axis": axis, "params": given, "prediction": prediction.tolist()})
    out = {
        "versions": {"pykrige": pykrige.__version__, "numpy": np.__version__, "scipy": scipy.__version__},
        "settings": {"nlags": NLAGS, "weight": False, "coordinates": "x, y (, r) を Wafer 半径で割った値",
                     "uk_drift": "regional_linear", "n_coincident": N_COINCIDENT},
        "auto": auto, "fixed": fixed, "pinv": pinv,
    }
    path = HERE / "pykrige_reference.json"
    path.write_text(json.dumps(out, allow_nan=False, separators=(",", ":")), encoding="utf-8")
    print(f"{path.name}: auto {len(auto)} 件、fixed {len(fixed)} 件、pinv {len(pinv)} 件（PyKrige {pykrige.__version__}）")


if __name__ == "__main__":
    main()
