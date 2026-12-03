function runAlignmentEstimationAppStandard()
%RUNALIGNMENTESTIMATIONAPPSTANDARD LUCAS の通常版を起動する（通常版のスタンドアローン版の入口）。
%   通常版は、比べる手法を RT モデル以外、計測点の選び方を Shot 単位の I 最適・D 最適・ランダム、GPR の質的変数を加法
%   カーネル、Overlay 補正を組み込みの式だけにし、ヘルプを除いた版（設定の欄が少ないので起動が速い。alignest.editionSettings）。すべての設定を使う Pro 版は
%   runAlignmentEstimationApp。MATLAB では、このフォルダで runAlignmentEstimationAppStandard と入力する。
%   スタンドアローン版（exe）では、画面を閉じるまで終わらないように待つ。
app = AlignmentEstimationApp(true, true, "standard");
if isdeployed
    waitfor(app.Figure);
end
end
