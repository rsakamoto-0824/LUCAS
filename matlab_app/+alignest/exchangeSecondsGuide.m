function seconds = exchangeSecondsGuide(nShots, nStarts, nCandidates)
%EXCHANGESECONDSGUIDE 制約付き I 最適（交換法）で、1 Wafer の学習パターン1つを作る時間の目安 [秒]。
%   seconds = alignest.exchangeSecondsGuide(nShots, nStarts, nCandidates)   % nShots は並びでもよい（要素ごとの目安）
%   目安 = 初期配置 1 つ・学習 Shot 1 つあたりの秒数 × 学習 Shot 数 × 初期配置の数 × (候補 Shot 数 / REFERENCE_CANDIDATES)。
%   交換法は初期配置ごとに同じ計算をくり返すので、時間は初期配置の数にほぼ比例する。初期配置 1 つ・学習 Shot 1 つあたりの
%   秒数は、この PC で測った値（alignest.runTimeModel の secondsPerShotStart。同梱の模擬データ：候補 99 Shot・396 Mark、
%   基準モデル 5次（説明変数 X・Y・半径）、反復の上限 300 で、I 最適・D 最適の学習 Shot 10・20・40 を測った中央値。
%   docs/run_time_benchmark/_src/benchmark_run_times.m）。PC の性能・データの大きさで変わる。
%   学習パターンは候補 Shot と Mark が同じ Wafer で使い回すので、評価全体では「配置の種類の数」倍になる。
model = alignest.runTimeModel();
SECONDS_PER_SHOT_START = model.secondsPerShotStart;
REFERENCE_CANDIDATES = 99;
seconds = SECONDS_PER_SHOT_START * double(nShots) * double(nStarts) * double(nCandidates) / REFERENCE_CANDIDATES;
end
