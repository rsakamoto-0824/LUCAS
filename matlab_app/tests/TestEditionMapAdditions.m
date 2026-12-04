classdef TestEditionMapAdditions < matlab.unittest.TestCase
    %TESTEDITIONMAPADDITIONS 2026-12（4回目）に変えた機能を確かめる：版の表示（Pro 版だけ「Pro 版」と出す）、ヘルプは
    %   Pro 版だけ、通常版の計測点の選び方に D 最適、通常版の GPR の質的変数（プルダウン・加法カーネル）、ばらつき分解の
    %   縦軸の切り替え（タブを後から作る画面）、「4. Waferごとのマップ」の図（Wafer 上・Shot を重ねる・1つの Shot）と表示
    %   （ベクトル・X・Y・グリッド）。

    properties
        Root
    end

    methods (TestClassSetup)
        function addPath(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
        end
    end

    methods (Test)
        function editionLabelsAndHelp(testCase)
            % 題名・Home の版の表示は Pro 版だけ。ヘルプ（メニュー・Home のボタン）も Pro 版だけ
            pro = AlignmentEstimationApp(false, true);
            cleanupPro = onCleanup(@() delete(pro));
            standard = AlignmentEstimationApp(false, true, "standard");
            cleanupStandard = onCleanup(@() delete(standard));
            testCase.verifyEqual(string(pro.Figure.Name), "LUCAS（Pro 版）");
            testCase.verifyEqual(string(standard.Figure.Name), "LUCAS");
            testCase.verifyEqual(pro.showVersionInfo().edition, "Pro 版");
            testCase.verifyEqual(standard.showVersionInfo().edition, "");
            testCase.verifyFalse(contains(string(standard.Controls.homeVersion.Text), "版　"), "通常版は版の名前を出さない");
            testCase.verifyNotEmpty(findall(pro.Figure, 'Type', 'uimenu', 'Text', 'ヘルプ'));
            testCase.verifyEmpty(findall(standard.Figure, 'Type', 'uimenu', 'Text', 'ヘルプ'), "通常版はヘルプのメニューが無い");
            buttonTexts = @(app) string(get(findall(app.Tabs.home, 'Type', 'uibutton'), 'Text'));
            testCase.verifyTrue(any(contains(buttonTexts(pro), "ヘルプ")), "Pro 版は Home にヘルプのボタン");
            testCase.verifyFalse(any(contains(buttonTexts(standard), "ヘルプ")), "通常版は Home にヘルプのボタンが無い");
            testCase.verifyError(@() standard.openHelp(), 'alignest:edition');
            for app = [pro, standard]
                testCase.verifyEmpty(findall(app.Figure, 'Type', 'uimenu', 'Text', '画面の大きさに合わせる'));
                testCase.verifyFalse(ismethod(app, 'fitToScreen'));
            end
        end

        function standardTextsDoNotPointToHelp(testCase)
            % 通常版はヘルプが無いので、説明文（ツールチップ・文字）に「ヘルプ」を出さない。Pro 版は出す
            for edition = ["standard", "pro"]
                app = AlignmentEstimationApp(false, false, edition);
                cleanup = onCleanup(@() delete(app));
                count = 0;
                for item = reshape(findall(app.Figure), 1, [])
                    for name = ["Tooltip", "Text"]
                        if isprop(item, name) && (ischar(item.(name)) || isstring(item.(name)) || iscellstr(item.(name)))
                            count = count + any(contains(string(item.(name)), "ヘルプ"));
                        end
                    end
                end
                if edition == "standard"
                    testCase.verifyEqual(count, 0, "通常版の説明文はヘルプを指さない");
                else
                    testCase.verifyGreaterThan(count, 0, "Pro 版は「式はヘルプ」などを出す");
                end
                delete(app);
            end
        end

        function standardSamplingAndGprFactors(testCase)
            % 通常版：計測点の選び方に D 最適。GPR の質的変数はプルダウン（使わない・加法カーネル・両方）
            testCase.verifyEqual(alignest.standardSamplingMethods(), ["ioptimal", "doptimal", "random", "excel"]);
            settings = alignest.defaultSettings();
            settings.sampling.method = ["doptimal", "poisson"];
            settings.methods.gpr.factorModes = ["none", "basis", "backfit"];
            [standard, changes] = alignest.editionSettings(settings, "standard");
            testCase.verifyEqual(standard.sampling.method, "doptimal");
            testCase.verifyEqual(standard.methods.gpr.factorModes, ["none", "additive"], "ほかの扱い方は加法カーネルにする");
            testCase.verifyTrue(any(contains(changes, "加法カーネル")));
            settings.methods.gpr.factorModes = "basis_int";
            testCase.verifyEqual(alignest.editionSettings(settings, "standard").methods.gpr.factorModes, "additive");
            app = AlignmentEstimationApp(false, false, "standard");
            cleanup = onCleanup(@() delete(app));
            c = app.Controls;
            testCase.verifyTrue(any(string(c.samplingMethod.ItemsData) == "doptimal"));
            testCase.verifyEqual(string(c.gprFactorMode.ItemsData), ["none", "additive", "both"]);
            testCase.verifyEqual(string(c.factorModes(1).Parent.Visible), "off", "6つの扱い方のチェックは出さない");
            expected = {"none", "additive", ["none", "additive"]};
            values = ["none", "additive", "both"];
            for k = 1:numel(values)
                c.gprFactorMode.Value = char(values(k));
                c.gprFactorMode.ValueChangedFcn(c.gprFactorMode, []);
                testCase.verifyEqual(app.Settings.methods.gpr.factorModes, expected{k});
            end
            c.samplingMethod.Value = {'doptimal'};   % 複数選べる一覧
            c.samplingMethod.ValueChangedFcn(c.samplingMethod, []);
            testCase.verifyTrue(any(app.Settings.sampling.method == "doptimal"), "D 最適のまま");
            pro = AlignmentEstimationApp(false, false);
            cleanupPro = onCleanup(@() delete(pro));
            testCase.verifyEmpty(pro.Controls.gprFactorMode, "Pro 版はチェックで扱い方を選ぶ");
        end

        function varianceQuantitySwitchWithLazyTabs(testCase)
            % ばらつき分解の縦軸を切り替えても、まだ作っていない結果のタブがあってもエラーにならない
            for edition = ["pro", "standard"]
                app = AlignmentEstimationApp(false, true, edition);
                cleanup = onCleanup(@() delete(app));
                app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
                app.applyMapping();
                for kind = ["nested", "components"]
                    app.decomposeDataVariance("", kind);   % データ読込のタブ（ばらつき分解）だけを作って描く
                    control = app.Controls.varianceQuantity;
                    for value = control.ItemsData
                        control.Value = value{1};
                        testCase.verifyWarningFree(@() control.ValueChangedFcn(control, []), ...
                            edition + "・" + kind + " の " + string(value{1}));
                    end
                end
                testCase.verifyFalse(any(app.BuiltTabs == "results"), "結果のタブは作らない");
                delete(app);
            end
        end

        function mapViewsAndModes(testCase)
            % 「4. Waferごとのマップ」：右の欄（並べて比べる・スタックの分け方）は無く、図と表示の組み合わせをすべて描ける
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            app.runEvaluationNow(false);
            c = app.Controls;
            testCase.verifyFalse(any(isfield(c, ["mapSide", "mapConditions", "mapStackBy", "mapStackAll", ...
                "mapCompareValue", "comparePanel"])));
            testCase.verifyEqual(string(c.mapView.ItemsData), ["wafer", "stack", "shot"]);
            testCase.verifyTrue(any(string(c.mapMode.ItemsData) == "grid"));
            plan = string(c.mapPlan.Items{1});
            group = numel(c.mapWafer.Items);   % 最後は平均
            for content = ["estimate", "overlay"]
                for option = [1, group]
                    for view = ["wafer", "stack", "shot"]
                        for mode = ["vector", "X", "Y", "grid"]
                            label = sprintf("%s・%d・%s・%s", content, option, view, mode);
                            app.showMap(option, plan, 1, mode, content, view);
                            testCase.verifyFalse(startsWith(string(c.mapInfo.Text), "⚠"), label);
                            for k = 1:3
                                testCase.verifyNotEmpty(c.mapAxes(k).Children, label + " の図 " + k);
                            end
                            testCase.verifyEqual(string(c.mapShot.Enable), string(onOff(view == "shot")), label);
                        end
                    end
                end
            end
            % 1つの Shot：選んだ Shot の点だけ。グリッドは Shot の線を描く
            shots = [c.mapShot.ItemsData{:}];
            app.showMap(1, plan, 1, "grid", "estimate", "shot", shots(1));
            testCase.verifyEqual(c.mapShot.Value, shots(1));
            testCase.verifyNotEmpty(findall(c.mapAxes(1), 'Type', 'line'));
            % 図の保存は3つの図（分散を並べないとき）
            app.showMap(1, plan, 1, "vector", "estimate", "wafer");
            testCase.verifyEqual(string(c.mapVarianceAxes.Visible), "off");
            texts = findall(app.Figure, 'Type', 'text');
            testCase.verifyEmpty(texts(arrayfun(@(t) ~all(isfinite(t.Position)), texts)), "文字の位置はすべて有限");
        end
    end
end

function state = onOff(value)
state = 'off';
if value
    state = 'on';
end
end
