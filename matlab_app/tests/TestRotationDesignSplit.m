classdef TestRotationDesignSplit < matlab.unittest.TestCase
    %TESTROTATIONDESIGNSPLIT 「8. 計測Mapローテ」の設計用・検証用の Wafer の分け方（Issue #13）を確かめる。
    %   並び順（割合・枚数）・境の日時・Lot で分けられること、ばらつき・計測マップは設計用の Wafer だけで決まり、
    %   検証用の Wafer の値だけを変えても選ばれるマップが変わらないこと、検証は検証用の Wafer だけで FB 側・検証側に
    %   分け、全計測とも同じ検証用の Wafer で比べること、分け方と Wafer の数が画面と Excel に出ることを確かめる。

    properties (Constant)
        N_WAFERS = 8   % 作る Wafer の数（2枚ずつ同じ Lot。読み込みの順は日時の新しい順）
    end

    properties
        Root
        Wafers   % alignest.designValidationSplit・markVariability に渡す Wafer（label・points・lot・dateTime）
    end

    methods (TestClassSetup)
        function makeWafers(testCase)
            testCase.Root = fileparts(fileparts(mfilename('fullpath')));
            addpath(testCase.Root);
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            unit = app.Data.units(1);
            base = alignest.rotationPoints(alignest.highOrderUnitPoints(unit), unit.marks.markNo);
            stream = RandStream('mt19937ar', 'Seed', 1);
            n = testCase.N_WAFERS;
            wafers = struct("label", {}, "points", {}, "lot", {}, "dateTime", {}, "operation", {}, "eqpId", {});
            for w = 1:n
                points = base;
                points.valueX = points.valueX + randn(stream, height(points), 1);
                points.valueY = points.valueY + randn(stream, height(points), 1);
                wafers(w) = struct("label", "W" + w, "points", points, "lot", "L" + ceil((n + 1 - w) / 2), ...
                    "dateTime", sprintf("2026/11/%02d 09:00:00", n + 1 - w), "operation", "", "eqpId", "");
            end
            testCase.Wafers = wafers;
        end
    end

    methods (Test)
        function splitKinds(testCase)
            wafers = testCase.Wafers;
            byRatio = alignest.designValidationSplit(wafers);   % 既定：日時の古い順に並べて前から 50%
            testCase.verifyEqual([wafers(byRatio.designIndex).label], ["W8", "W7", "W6", "W5"], "古い4枚が設計用");
            testCase.verifyEqual([wafers(byRatio.validationIndex).label], ["W4", "W3", "W2", "W1"]);
            testCase.verifyTrue(contains(byRatio.description, "設計用 4 枚（期間 2026/11/01 09:00〜2026/11/04 09:00、Lot L1・L2）"), ...
                byRatio.description);
            testCase.verifyTrue(contains(byRatio.description, "検証用 4 枚（期間 2026/11/05 09:00〜2026/11/08 09:00、Lot L3・L4）"));
            testCase.verifyEqual(byRatio.table.("役割"), [repmat("設計", 4, 1); repmat("検証", 4, 1)]);

            byCount = alignest.designValidationSplit(wafers, order="input", kind="count", value=3);
            testCase.verifyEqual([wafers(byCount.designIndex).label], ["W1", "W2", "W3"]);
            byTime = alignest.designValidationSplit(wafers, mode="dateTime", boundary="2026/11/03 00:00");
            testCase.verifyEqual([wafers(byTime.designIndex).label], ["W8", "W7"], "境の日時より前");
            testCase.verifyEqual(numel(byTime.validationIndex), 6);
            byLot = alignest.designValidationSplit(wafers, mode="lot", lots=["L1", "L3"]);
            testCase.verifyEqual(sort([wafers(byLot.designIndex).label]), sort(["W3", "W4", "W7", "W8"]));
            none = alignest.designValidationSplit(wafers, mode="none");
            testCase.verifyEqual(none.designIndex, none.validationIndex, "分けないときは同じ Wafer");
            testCase.verifyTrue(contains(none.description, "分けない"));

            testCase.verifyError(@() alignest.designValidationSplit(wafers, kind="count", value=7), 'alignest:designSplit');
            testCase.verifyError(@() alignest.designValidationSplit(wafers, mode="dateTime", boundary="あした"), ...
                'alignest:designSplit');
            testCase.verifyError(@() alignest.designValidationSplit(wafers, mode="lot", lots="L9"), 'alignest:designSplit');
            testCase.verifyError(@() alignest.designValidationSplit(wafers, mode="lot"), 'alignest:designSplit');
            noTime = wafers;
            noTime(2).dateTime = "";
            testCase.verifyError(@() alignest.designValidationSplit(noTime, mode="dateTime", boundary="2026/11/03"), ...
                'alignest:designSplit');
        end

        function validationValuesDoNotChangeTheMap(testCase)
            % 検証用の Wafer の値だけを変えても、ばらつき・選ばれる計測マップは変わらない
            wafers = testCase.Wafers;
            split = alignest.designValidationSplit(wafers);
            maps = designMaps(wafers, split);
            changed = wafers;
            for k = reshape(split.validationIndex, 1, [])
                changed(k).points.valueX = 50 * changed(k).points.valueX + 300;
                changed(k).points.valueY = -20 * changed(k).points.valueY;
            end
            changedSplit = alignest.designValidationSplit(changed);
            testCase.verifyEqual(changedSplit.designIndex, split.designIndex);
            changedMaps = designMaps(changed, changedSplit);
            testCase.verifyEqual(changedMaps.membership, maps.membership, "選ばれるマップは同じ");
            testCase.verifyEqual(changedMaps.table.rank, maps.table.rank);
            % 分けないと検証の値がマップの選定に入る（比べのため）
            none = alignest.designValidationSplit(wafers, mode="none");
            noneChanged = alignest.designValidationSplit(changed, mode="none");
            testCase.verifyNotEqual(designMaps(changed, noneChanged).table.rank, designMaps(wafers, none).table.rank);
        end

        function appUsesDesignAndValidationWafers(testCase)
            % 画面：ばらつきは設計用だけ、検証は検証用だけ（全計測も同じ検証用の Wafer）。分け方は画面・履歴・Excel に出る
            app = AlignmentEstimationApp(false);
            cleanup = onCleanup(@() delete(app));
            app.loadFile(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'));
            app.applyMapping();
            labels = string({app.Data.units.label});
            nUnits = numel(labels);
            c = app.Controls;
            testCase.verifyEqual(string(c.rotationDesignMode.Value), "order", "初期値は並び順で分ける");
            variability = app.computeRotationVariability("shot", "max", designMode="order", designOrder="input", ...
                designKind="count", designValue=3);
            split = variability.split;
            testCase.verifyEqual(variability.nWafers, 3, "ばらつきは設計用の3枚だけ");
            testCase.verifyEqual(variability.labels, labels(1:3));
            testCase.verifyNumElements(split.validationIndex, nUnits - 3);
            testCase.verifyTrue(contains(string(c.rotationInfo.Text), "設計用 3 枚"));
            testCase.verifyEqual(height(c.rotationDesignTable.Data), nUnits);
            testCase.verifyTrue(contains(string(c.rotationDesignInfo.Text), "検証用 " + (nUnits - 3) + " 枚"));
            app.makeRotationMaps("sigma3Length", 75, 2, thresholdKind="percent");
            result = app.runRotationFeedback(order="input", splitKind="count", splitValue=1, compareFull=true);
            roles = result.assignment.role;
            testCase.verifyEqual(nnz(roles == "FB") + nnz(roles == "検証"), nUnits - 3, "検証は検証用の Wafer だけ");
            testCase.verifyEqual(nnz(startsWith(roles, "設計")), 3, "設計用の Wafer も表に出す（検証には使わない）");
            testCase.verifyFalse(any(ismember(result.assignment.wafer(roles == "FB" | roles == "検証"), labels(1:3))));
            testCase.verifyTrue(startsWith(result.description, split.description));
            history = c.rotationHistoryTable.Data;
            testCase.verifyEqual(history.("検証用 Wafer"), repmat(nUnits - 3, 2, 1), "全計測も同じ検証用の Wafer");
            testCase.verifyTrue(all(contains(history.("入力（設計用・検証用）"), "設計用 3 枚")));
            testCase.verifyGreaterThan(history.("FB 側で計測した点")(1), history.("FB 側で計測した点")(2), ...
                "全計測の方が計測した点が多い");
            file = [tempname, '.xlsx'];
            removeFile = onCleanup(@() delete(file));
            app.exportRotationMapsTo(file);
            notes = readcell(file, 'Sheet', '説明');
            testCase.verifyTrue(any(contains(string(notes(cellfun(@ischar, notes))), "設計用 3 枚")));

            % 境の日時・Lot の欄、分けない（以前と同じ）
            testCase.verifyError(@() app.computeRotationVariability("", "", designMode="lot", designLots="NoSuchLot"), ...
                'alignest:designSplit');
            all_ = app.computeRotationVariability("", "", designMode="none");
            testCase.verifyEqual(all_.nWafers, nUnits);
            testCase.verifyEqual(c.rotationDesignGrid.RowHeight, {0, 0, 0});
            c.rotationDesignMode.Value = 'lot';
            c.rotationDesignMode.ValueChangedFcn([], []);
            testCase.verifyGreaterThan(c.rotationDesignGrid.RowHeight{3}, 0, "Lot の一覧を出す");
            testCase.verifyEmpty(app.RotationVariability, "分け方を変えたら求め直す");
        end

        function appUsesLotCountAndShowsSplitInOutputs(testCase)
            raw = readtable(fullfile(testCase.Root, 'sample_data', 'sample_alignment.csv'), 'TextType', 'string');
            [~, ~, waferIndex] = unique(string(raw.WaferId), 'stable');
            raw.DateTime = compose("2026/10/%02d 09:00:00", waferIndex);
            raw.LotId = repmat("A-NEW", height(raw), 1);
            raw.LotId(waferIndex <= 2) = "Z-OLD";
            files = testCase.applyFixture(matlab.unittest.fixtures.TemporaryFolderFixture);
            input = fullfile(files.Folder, 'lots.csv');
            writetable(raw, input);
            app = AlignmentEstimationApp(false);
            testCase.addTeardown(@() delete(app));
            app.loadFile(input);
            app.applyMapping();
            app.setRotationInput("data");
            c = app.Controls;

            testCase.verifyEqual(c.rotationDesignValue.Value, 0.5, "既定の割合は 50%");
            c.rotationDesignOrder.Value = 'lot';
            c.rotationDesignKind.Value = 'lotCount';
            c.rotationDesignKind.ValueChangedFcn([], []);
            testCase.verifyEqual(string(c.rotationDesignOrder.Value), "dateTime");
            testCase.verifyEqual(string(c.rotationDesignOrder.Enable), "off");
            testCase.verifyEqual(c.rotationDesignValue.Value, 1);

            variability = app.computeRotationVariability("shot", "max");
            split = variability.split;
            testCase.verifyEqual(variability.nWafers, 2);
            testCase.verifyEqual(unique(split.table.LotID(split.table.("役割") == "設計")), "Z-OLD");
            testCase.verifyEqual(unique(split.table.LotID(split.table.("役割") == "検証")), "A-NEW");
            testCase.verifyTrue(contains(string(c.rotationDesignInfo.Text), split.designText));
            testCase.verifyTrue(contains(string(c.rotationDesignInfo.Text), split.validationText));

            app.makeRotationMaps("sigma3Length", 75, 2, thresholdKind="percent");
            app.runRotationFeedback(order="input", splitKind="count", splitValue=1, compareFull=true);
            history = c.rotationHistoryTable.Data.("入力（設計用・検証用）");
            testCase.verifyTrue(all(contains(history, split.designText) & contains(history, split.validationText)));
            output = fullfile(files.Folder, 'maps.xlsx');
            app.exportRotationMapsTo(output);
            notes = readcell(output, 'Sheet', '説明');
            text = string(notes(cellfun(@ischar, notes)));
            testCase.verifyTrue(any(contains(text, split.designText) & contains(text, split.validationText)));

            c.rotationDesignKind.Value = 'ratio';
            c.rotationDesignKind.ValueChangedFcn([], []);
            testCase.verifyEqual(string(c.rotationDesignOrder.Enable), "on");
            testCase.verifyEmpty(c.rotationDesignTable.Data);
            testCase.verifyFalse(contains(string(c.rotationDesignInfo.Text), split.designText));
            ratio = app.computeRotationVariability("shot", "max", designValue=0.6);
            testCase.verifyNotEqual(ratio.split.warning, "");
            testCase.verifyTrue(contains(string(c.rotationInfo.Text), ratio.split.warning));
        end
    end
end

function maps = designMaps(wafers, split)
% 設計用の Wafer のばらつきで、累積 75% をしきい値にした計測マップ（2枚）を作る
variability = alignest.markVariability(wafers(split.designIndex));
maps = alignest.rotationMaps(variability, "sigma3Length", 75, 2, thresholdKind="percent");
end
