function [settings, changes] = editionSettings(settings, edition)
%EDITIONSETTINGS 通常版で使えない設定を、通常版で使える設定に直す（Pro 版はそのまま）。
%   [settings, changes] = alignest.editionSettings(settings, edition)
%   edition："standard"（通常版）・"pro"（Pro 版）。通常版で使えるのは次のとおり（ほかの設定・タブは Pro 版と同じ）。
%   - 比べる手法：RT モデル・GAM 以外のすべて（GPR・TPS・RBF・Kriging・Universal Kriging・XY 多項式・Fringe Zernike。
%     RT モデルと GAM は使わない）。GPR の質的変数の扱いは「使わない」と「加法カーネル」だけ（ほかの扱い方を選んでいれば
%     加法カーネルにする）
%   - 計測点の選び方：I 最適・D 最適・ランダム・Excel 取込（alignest.standardSamplingMethods）。データの粒度は Shot 単位・
%     Mark 単位のどちらも使える。Sobol 列・ポアソンディスクは使わない（残らなければ I 最適）。Excel 取込は、Excel・CSV
%     ファイルと「8. 計測Mapローテ」の計測マップ（alignest.rotationLayoutSource）のどちらから取り込んだものも使える
%   - Overlay 補正の成分：組み込みの式だけ（「式を入力」は使わない。Wafer 成分は次数、Shot 共通成分は「なし」、
%     Shot ごとの成分は「1次」にする）
%   changes：直した項目の説明（設定を読み込んだときの知らせに使う。直すものが無ければ空）。
arguments
    settings struct
    edition (1, 1) string {mustBeMember(edition, ["standard", "pro"])}
end
STANDARD_SAMPLING = alignest.standardSamplingMethods();
STANDARD_GPR_FACTOR_MODES = ["none", "additive"];   % 通常版の GPR の質的変数の扱い（使わない・加法カーネル）
changes = strings(0, 1);
if edition == "pro"
    return
end
% 比べる手法
methods = settings.methods;
proMethods = {"RT モデル", ["rt", "enabled"]; "GAM", ["gam", "enabled"]};   % Pro 版だけの手法
dropped = strings(1, 0);
for k = 1:size(proMethods, 1)
    path = proMethods{k, 2};
    if isfield(methods, path(1)) && isfield(methods.(path(1)), path(2)) && logical(methods.(path(1)).(path(2)))
        methods.(path(1)).(path(2)) = false;
        dropped(end + 1) = proMethods{k, 1}; %#ok<AGROW>
    end
end
if ~isempty(dropped)
    changes(end + 1) = "比べる手法：" + strjoin(dropped, "・") + "（RT モデル・GAM は Pro 版の手法）";
end
% GPR の質的変数の扱い：使わない・加法カーネルだけ（同時推定・Backfitting・交互作用は加法カーネルにする）
if isfield(methods, "gpr") && isfield(methods.gpr, "factorModes")
    modes = reshape(string(methods.gpr.factorModes), 1, []);
    kept = modes(ismember(modes, STANDARD_GPR_FACTOR_MODES));
    if any(~ismember(modes, STANDARD_GPR_FACTOR_MODES))
        kept = unique([kept, "additive"], 'stable');
        [~, labels] = alignest.models.gprFactorModes();
        [~, position] = ismember(modes(~ismember(modes, STANDARD_GPR_FACTOR_MODES)), alignest.models.gprFactorModes());
        if ~isfield(methods.gpr, "enabled") || methods.gpr.enabled   % 使わない GPR の設定は黙って直す
            changes(end + 1) = "GPR の質的変数の扱い：" + strjoin(labels(position), "・") + " → 加法カーネル";
        end
    end
    if isempty(kept)
        kept = "none";
    end
    methods.gpr.factorModes = kept;
end
settings.methods = methods;
% 計測点の選び方（I 最適・D 最適・ランダム・Excel 取込。Shot 単位・Mark 単位のどちらも）
sampling = settings.sampling;
unit = "shot";
if isfield(sampling, "unit") && string(sampling.unit) == "mark"
    unit = "mark";
end
chosen = alignest.convertSamplingMethods(string(sampling.method), unit);   % 選んだ粒度の選び方にそろえる
[unitMethods, names] = alignest.samplingUnitMethods(unit);
allowed = alignest.convertSamplingMethods(STANDARD_SAMPLING, unit);
removedMethods = setdiff(chosen, allowed, 'stable');
kept = chosen(ismember(chosen, allowed));
if isempty(kept)
    kept = alignest.convertSamplingMethods("ioptimal", unit);
end
if ~isempty(removedMethods)
    [~, position] = ismember(removedMethods, unitMethods);
    changes(end + 1) = "計測点の選び方：" + strjoin(names(position), "・") + "（使えるのは I 最適・D 最適・ランダム・Excel 取込）";
end
sampling.method = kept;
settings.sampling = sampling;
% Overlay 補正の成分（式を入力しない）
if isfield(settings, "overlay")
    overlay = settings.overlay;
    formulas = strings(1, 0);
    if isfield(overlay, "waferUseFormula") && logical(overlay.waferUseFormula)
        overlay.waferUseFormula = false;
        formulas(end + 1) = "Wafer 成分";
    end
    if isfield(overlay, "shotCommon") && string(overlay.shotCommon) == "formula"
        overlay.shotCommon = "none";
        formulas(end + 1) = "Shot 共通成分";
    end
    if isfield(overlay, "perShot") && string(overlay.perShot) == "formula"
        overlay.perShot = "linear";
        formulas(end + 1) = "Shot ごとの成分";
    end
    settings.overlay = overlay;
    if ~isempty(formulas)
        changes(end + 1) = "Overlay 補正の式：" + strjoin(formulas, "・") + "（組み込みの式にする）";
    end
end
end
